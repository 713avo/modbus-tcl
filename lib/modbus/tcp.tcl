# tcp.tcl - Modbus TCP transport layer
#
# Part of the modbus package for Tcl
# Implements TCP/IP communication for Modbus TCP

namespace eval ::modbus::tcp {
    variable connections
    array set connections {}

    variable handleCounter 0

    # MBAP Header structure:
    # - Transaction ID (2 bytes)
    # - Protocol ID (2 bytes, always 0 for Modbus)
    # - Length (2 bytes, Unit ID + PDU length)
    # - Unit ID (1 byte)

    variable PROTOCOL_ID 0
    variable DEFAULT_PORT 502

    # Connect to Modbus TCP server
    # Args:
    #   host     - Server hostname or IP
    #   port     - Server port (default 502)
    #   options  - Configuration options
    # Returns:
    #   Connection handle
    proc connect {host {port ""} args} {
        variable connections
        variable DEFAULT_PORT
        variable handleCounter

        if {$port eq ""} {
            set port $DEFAULT_PORT
        }

        # Parse options
        array set opts {
            timeout     5000
            retries     3
            keepalive   1
        }

        foreach {key value} $args {
            set key [string trimleft $key -]
            if {![info exists opts($key)]} {
                error "Unknown option: -$key"
            }
            set opts($key) $value
        }

        # Connect with timeout
        set chan [socket -async $host $port]

        # Configure channel
        fconfigure $chan \
            -translation binary \
            -buffering full \
            -blocking 0

        # Wait for connection with timeout
        set startTime [clock milliseconds]
        while {1} {
            if {![catch {fconfigure $chan -peername}]} {
                break
            }
            if {[clock milliseconds] - $startTime > $opts(timeout)} {
                catch {close $chan}
                error "Connection timeout to $host:$port"
            }
            after 10
            update
        }

        # Enable keepalive if requested
        if {$opts(keepalive)} {
            catch {fconfigure $chan -keepalive 1}
        }

        set handle "tcp[incr handleCounter]"

        set connections($handle) [list \
            channel $chan \
            host $host \
            port $port \
            timeout $opts(timeout) \
            retries $opts(retries) \
            transactionId 0 \
        ]

        return $handle
    }

    # Disconnect from server
    proc disconnect {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        catch {::close $conn(channel)}
        unset connections($handle)
    }

    # Alias for disconnect
    proc close {handle} {
        disconnect $handle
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
                timeout - retries {
                    set conn($key) $value
                }
                default {
                    error "Cannot change option: -$key"
                }
            }
        }

        set connections($handle) [array get conn]
    }

    # Send request and receive response
    # Args:
    #   handle    - Connection handle
    #   unitId    - Unit ID (usually 0 or 255 for TCP)
    #   pdu       - Protocol Data Unit (binary)
    # Returns:
    #   Response PDU (binary)
    proc transaction {handle unitId pdu} {
        variable connections
        variable PROTOCOL_ID

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)
        set chan $conn(channel)
        set timeout $conn(timeout)
        set retries $conn(retries)

        # Increment transaction ID
        set transactionId [expr {($conn(transactionId) + 1) & 0xFFFF}]
        set conn(transactionId) $transactionId
        set connections($handle) [array get conn]

        # Build MBAP header + PDU
        set pduLen [string length $pdu]
        set length [expr {$pduLen + 1}] ;# +1 for Unit ID

        set mbap [binary format SSSS \
            $transactionId \
            $PROTOCOL_ID \
            $length \
            $unitId]

        # Note: We need big-endian format, but binary format S is native
        # Reformat as big-endian
        set mbap [binary format SuSuSuc \
            $transactionId \
            $PROTOCOL_ID \
            $length \
            $unitId]

        set request "${mbap}${pdu}"

        set lastError ""

        for {set attempt 0} {$attempt <= $retries} {incr attempt} {
            # Check if connection is still alive
            if {[eof $chan]} {
                set lastError "Connection closed"
                break
            }

            # Send request
            if {[catch {
                puts -nonewline $chan $request
                flush $chan
            } err]} {
                set lastError "Send failed: $err"
                continue
            }

            # Read response
            set response [readResponse $chan $timeout $transactionId]

            if {$response eq ""} {
                set lastError "Timeout waiting for response"
                continue
            }

            return $response
        }

        error "Modbus TCP transaction failed after [expr {$retries + 1}] attempts: $lastError"
    }

    # Read and parse response
    proc readResponse {chan timeout transactionId} {
        set startTime [clock milliseconds]
        set header ""

        # Read MBAP header (7 bytes)
        while {[string length $header] < 7} {
            if {[clock milliseconds] - $startTime > $timeout} {
                return ""
            }
            if {[eof $chan]} {
                return ""
            }
            append header [read $chan [expr {7 - [string length $header]}]]
            if {[string length $header] < 7} {
                after 1
            }
        }

        # Parse header
        binary scan $header SuSuSuc respTransId protocolId length unitId

        # Verify transaction ID
        if {$respTransId != $transactionId} {
            # Wrong transaction, try to read another
            return ""
        }

        # Verify protocol ID
        if {$protocolId != 0} {
            return ""
        }

        # Read PDU (length - 1 for unit ID already counted)
        set pduLen [expr {$length - 1}]
        set pdu ""

        while {[string length $pdu] < $pduLen} {
            if {[clock milliseconds] - $startTime > $timeout} {
                return ""
            }
            if {[eof $chan]} {
                return ""
            }
            append pdu [read $chan [expr {$pduLen - [string length $pdu]}]]
            if {[string length $pdu] < $pduLen} {
                after 1
            }
        }

        return $pdu
    }

    # Get connection info
    proc info {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        return $connections($handle)
    }

    # Check if handle is valid and connected
    proc isConnected {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            return 0
        }

        array set conn $connections($handle)
        if {[catch {fconfigure $conn(channel) -peername}]} {
            return 0
        }

        return 1
    }

    # List all connections
    proc list {} {
        variable connections
        return [array names connections]
    }

    # Reconnect a closed connection
    proc reconnect {handle} {
        variable connections

        if {![info exists connections($handle)]} {
            error "Invalid handle: $handle"
        }

        array set conn $connections($handle)

        # Close old channel if still open
        catch {::close $conn(channel)}

        # Reconnect
        set chan [socket -async $conn(host) $conn(port)]

        fconfigure $chan \
            -translation binary \
            -buffering full \
            -blocking 0

        # Wait for connection
        set startTime [clock milliseconds]
        while {1} {
            if {![catch {fconfigure $chan -peername}]} {
                break
            }
            if {[clock milliseconds] - $startTime > $conn(timeout)} {
                catch {close $chan}
                error "Reconnection timeout"
            }
            after 10
            update
        }

        set conn(channel) $chan
        set connections($handle) [array get conn]

        return $handle
    }
}

# Modbus TCP Server implementation
namespace eval ::modbus::tcp::server {
    variable servers
    array set servers {}

    variable clients
    array set clients {}

    variable serverCounter 0

    # Start a Modbus TCP server
    # Args:
    #   port      - Port to listen on
    #   callback  - Callback proc for handling requests
    #   options   - Server options
    # Returns:
    #   Server handle
    proc start {port callback args} {
        variable servers
        variable serverCounter

        array set opts {
            maxclients  10
        }

        foreach {key value} $args {
            set key [string trimleft $key -]
            if {![info exists opts($key)]} {
                error "Unknown option: -$key"
            }
            set opts($key) $value
        }

        set sock [socket -server [list ::modbus::tcp::server::acceptClient $callback] $port]

        set handle "server[incr serverCounter]"

        set servers($handle) [list \
            socket $sock \
            port $port \
            callback $callback \
            maxclients $opts(maxclients) \
            clients {} \
        ]

        return $handle
    }

    # Stop server
    proc stop {handle} {
        variable servers
        variable clients

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        # Close all client connections
        foreach clientHandle $srv(clients) {
            catch {
                array set cl $clients($clientHandle)
                close $cl(channel)
            }
            catch {unset clients($clientHandle)}
        }

        # Close server socket
        catch {close $srv(socket)}

        unset servers($handle)
    }

    # Accept incoming client connection
    proc acceptClient {callback chan addr port} {
        variable clients

        fconfigure $chan \
            -translation binary \
            -buffering full \
            -blocking 0

        set handle "client[clock microseconds]"

        set clients($handle) [list \
            channel $chan \
            address $addr \
            port $port \
            callback $callback \
        ]

        # Set up readable event
        fileevent $chan readable [list ::modbus::tcp::server::handleRead $handle]
    }

    # Handle incoming data
    proc handleRead {handle} {
        variable clients

        if {![info exists clients($handle)]} {
            return
        }

        array set cl $clients($handle)
        set chan $cl(channel)

        if {[eof $chan]} {
            catch {close $chan}
            unset clients($handle)
            return
        }

        # Try to read MBAP header
        set header [read $chan 7]
        if {[string length $header] < 7} {
            return
        }

        binary scan $header SuSuSuc transId protocolId length unitId

        if {$protocolId != 0} {
            return
        }

        # Read PDU
        set pduLen [expr {$length - 1}]
        set pdu [read $chan $pduLen]

        if {[string length $pdu] < $pduLen} {
            return
        }

        # Call user callback
        if {[catch {
            set response [{*}$cl(callback) $unitId $pdu]
        } err]} {
            # Build exception response
            binary scan $pdu c fc
            set response [::modbus::protocol::buildException [expr {$fc & 0xFF}] 0x04]
        }

        # Send response
        set respLen [expr {[string length $response] + 1}]
        set mbap [binary format SuSuSuc $transId 0 $respLen $unitId]

        puts -nonewline $chan "${mbap}${response}"
        flush $chan
    }

    # List connected clients
    proc clients {handle} {
        variable servers
        variable clients

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        set result {}
        foreach clientHandle [array names clients] {
            array set cl $clients($clientHandle)
            lappend result [list handle $clientHandle address $cl(address) port $cl(port)]
        }

        return $result
    }
}
