# rtu.tcl - Modbus RTU (serial) transport layer
#
# Part of the modbus package for Tcl
# Implements serial communication for Modbus RTU

namespace eval ::modbus::rtu {
    variable connections
    array set connections {}

    variable defaultConfig
    array set defaultConfig {
        baudrate    9600
        databits    8
        parity      none
        stopbits    1
        timeout     1000
        retries     3
        interframe  0
    }

    # Open a serial connection
    # Args:
    #   port     - Serial port (e.g., /dev/ttyUSB0, COM1)
    #   options  - Configuration options
    # Returns:
    #   Connection handle
    proc open {port args} {
        variable connections
        variable defaultConfig

        # Parse options
        array set opts [array get defaultConfig]
        foreach {key value} $args {
            set key [string trimleft $key -]
            if {![info exists opts($key)]} {
                error "Unknown option: -$key"
            }
            set opts($key) $value
        }

        # Calculate inter-frame delay based on baudrate
        # Modbus RTU requires 3.5 character times between frames
        if {$opts(interframe) == 0} {
            # 11 bits per character (start + 8 data + parity + stop)
            set charTime [expr {11.0 / $opts(baudrate) * 1000}]
            set opts(interframe) [expr {int(ceil($charTime * 3.5))}]
            if {$opts(interframe) < 2} {
                set opts(interframe) 2
            }
        }

        # Open serial port
        if {[catch {::open $port r+} chan]} {
            error "Failed to open serial port $port: $chan"
        }

        # Configure serial port
        if {[catch {
            fconfigure $chan \
                -mode "$opts(baudrate),$opts(parity),$opts(databits),$opts(stopbits)" \
                -translation binary \
                -buffering full \
                -blocking 0
        } err]} {
            catch {close $chan}
            error "Failed to configure serial port: $err"
        }

        # Generate connection handle
        set handle "rtu[incr ::modbus::rtu::handleCounter]"

        # Store connection info
        set connections($handle) [list \
            channel $chan \
            port $port \
            timeout $opts(timeout) \
            retries $opts(retries) \
            interframe $opts(interframe) \
            transactionId 0 \
        ]

        return $handle
    }

    # Initialize handle counter
    variable handleCounter 0

    # Close a serial connection
    proc close {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        catch {::close $conn(channel)}
        unset connections($handle)
    }

    # Configure connection parameters
    proc configure {handle args} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)

        foreach {key value} $args {
            set key [string trimleft $key -]
            switch -exact -- $key {
                timeout - retries - interframe {
                    set conn($key) $value
                }
                default {
                    error "Cannot change option after open: -$key"
                }
            }
        }

        set connections($handle) [array get conn]
    }

    # Send request and receive response
    # Args:
    #   handle    - Connection handle
    #   unitId    - Slave/unit ID (1-247)
    #   pdu       - Protocol Data Unit (binary)
    # Returns:
    #   Response PDU (binary) or throws error
    proc transaction {handle unitId pdu} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        set chan $conn(channel)
        set timeout $conn(timeout)
        set retries $conn(retries)
        set interframe $conn(interframe)

        # Build ADU: Unit ID + PDU + CRC
        set adu [binary format c $unitId]$pdu
        set adu [::modbus::crc::append $adu]

        set lastError ""

        for {set attempt 0} {$attempt <= $retries} {incr attempt} {
            # Clear any pending data
            read $chan

            # Inter-frame delay before sending
            after $interframe

            # Send request
            puts -nonewline $chan $adu
            flush $chan

            # Wait for response
            set response [readResponse $chan $timeout $interframe]

            if {$response eq ""} {
                set lastError "Timeout waiting for response"
                continue
            }

            # Verify CRC
            if {![::modbus::crc::verify $response]} {
                set lastError "CRC error in response"
                continue
            }

            # Strip CRC and extract unit ID
            set response [::modbus::crc::strip $response]
            binary scan $response c respUnitId
            set respUnitId [expr {$respUnitId & 0xFF}]

            if {$respUnitId != $unitId} {
                set lastError "Unit ID mismatch: expected $unitId, got $respUnitId"
                continue
            }

            # Return PDU (without unit ID)
            return [string range $response 1 end]
        }

        error "Modbus RTU transaction failed after [expr {$retries + 1}] attempts: $lastError"
    }

    # Read response from serial port
    proc readResponse {chan timeout interframe} {
        set startTime [clock milliseconds]
        set response ""
        set lastDataTime $startTime

        while {1} {
            set now [clock milliseconds]

            # Check overall timeout
            if {$now - $startTime > $timeout} {
                break
            }

            # Read available data
            set data [read $chan]
            if {[string length $data] > 0} {
                append response $data
                set lastDataTime $now
            } else {
                # Check for inter-frame timeout (end of message)
                if {[string length $response] > 0 && ($now - $lastDataTime) > $interframe} {
                    break
                }
                # Small delay to prevent busy-waiting
                after 1
            }
        }

        return $response
    }

    # Broadcast message (no response expected)
    proc broadcast {handle pdu} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        set chan $conn(channel)
        set interframe $conn(interframe)

        # Build ADU with broadcast address (0)
        set adu [binary format c 0]$pdu
        set adu [::modbus::crc::append $adu]

        # Inter-frame delay before sending
        after $interframe

        # Send request
        puts -nonewline $chan $adu
        flush $chan

        # Wait turnaround time
        after $interframe
    }

    # Get connection info
    proc info {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        return $connections($handle)
    }

    # Check if handle is valid
    proc isOpen {handle} {
        variable connections
        return [info exists connections($handle)]
    }

    # List all open connections
    proc list {} {
        variable connections
        return [array names connections]
    }
}

# Modbus ASCII transport (optional, less common)
namespace eval ::modbus::ascii {
    variable connections
    array set connections {}

    # LRC calculation for Modbus ASCII
    proc calculateLRC {data} {
        set lrc 0
        binary scan $data c* bytes
        foreach byte $bytes {
            set lrc [expr {($lrc + ($byte & 0xFF)) & 0xFF}]
        }
        return [expr {((-$lrc) & 0xFF)}]
    }

    # Convert binary to ASCII hex
    proc toAscii {data} {
        set result ":"
        binary scan $data H* hex
        append result [string toupper $hex]
        set lrc [calculateLRC $data]
        append result [format %02X $lrc]
        append result "\r\n"
        return $result
    }

    # Convert ASCII hex to binary
    proc fromAscii {data} {
        # Remove start colon and end CR LF
        set data [string trim $data ":\r\n"]
        if {[string length $data] < 4} {
            return ""
        }

        # Convert hex to binary
        set hex [string range $data 0 end-2]
        set lrcHex [string range $data end-1 end]

        set binary [binary format H* $hex]

        # Verify LRC
        set calcLRC [calculateLRC $binary]
        scan $lrcHex %x recvLRC

        if {$calcLRC != $recvLRC} {
            return ""
        }

        return $binary
    }

    # Open ASCII connection
    proc open {port args} {
        variable connections

        # Parse options with defaults
        array set opts {
            baudrate    9600
            databits    7
            parity      even
            stopbits    1
            timeout     1000
            retries     3
        }

        foreach {key value} $args {
            set key [string trimleft $key -]
            if {![info exists opts($key)]} {
                error "Unknown option: -$key"
            }
            set opts($key) $value
        }

        # Open serial port
        if {[catch {::open $port r+} chan]} {
            error "Failed to open serial port $port: $chan"
        }

        # Configure for ASCII mode
        if {[catch {
            fconfigure $chan \
                -mode "$opts(baudrate),$opts(parity),$opts(databits),$opts(stopbits)" \
                -translation {auto crlf} \
                -buffering line \
                -blocking 0
        } err]} {
            catch {close $chan}
            error "Failed to configure serial port: $err"
        }

        set handle "ascii[incr ::modbus::ascii::handleCounter]"

        set connections($handle) [list \
            channel $chan \
            port $port \
            timeout $opts(timeout) \
            retries $opts(retries) \
        ]

        return $handle
    }

    variable handleCounter 0

    proc close {handle} {
        variable connections
        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }
        array set conn $connections($handle)
        catch {::close $conn(channel)}
        unset connections($handle)
    }

    proc transaction {handle unitId pdu} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        set chan $conn(channel)
        set timeout $conn(timeout)
        set retries $conn(retries)

        # Build message
        set msg [binary format c $unitId]$pdu
        set asciiMsg [toAscii $msg]

        set lastError ""

        for {set attempt 0} {$attempt <= $retries} {incr attempt} {
            # Clear buffer
            read $chan

            # Send
            puts -nonewline $chan $asciiMsg
            flush $chan

            # Read response (wait for line ending with CR LF)
            set startTime [clock milliseconds]
            set response ""

            while {[clock milliseconds] - $startTime < $timeout} {
                if {[gets $chan line] >= 0} {
                    set response ":$line"
                    break
                }
                after 10
            }

            if {$response eq ""} {
                set lastError "Timeout"
                continue
            }

            set binary [fromAscii $response]
            if {$binary eq ""} {
                set lastError "LRC error"
                continue
            }

            binary scan $binary c respUnitId
            set respUnitId [expr {$respUnitId & 0xFF}]

            if {$respUnitId != $unitId} {
                set lastError "Unit ID mismatch"
                continue
            }

            return [string range $binary 1 end]
        }

        error "Modbus ASCII transaction failed: $lastError"
    }
}
