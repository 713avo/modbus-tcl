# crc.tcl - CRC-16 calculation for Modbus RTU
#
# Part of the modbus package for Tcl
# Implements CRC-16/MODBUS (polynomial 0x8005, reflected)

namespace eval ::modbus::crc {
    variable crcTable {}

    # Pre-computed CRC-16 lookup table for Modbus
    # Polynomial: 0x8005 (reflected: 0xA001)
    proc initTable {} {
        variable crcTable

        if {[llength $crcTable] > 0} {
            return
        }

        set crcTable [list]
        for {set i 0} {$i < 256} {incr i} {
            set crc $i
            for {set j 0} {$j < 8} {incr j} {
                if {$crc & 1} {
                    set crc [expr {($crc >> 1) ^ 0xA001}]
                } else {
                    set crc [expr {$crc >> 1}]
                }
            }
            lappend crcTable $crc
        }
    }

    # Calculate CRC-16 for binary data
    # Args:
    #   data - binary string
    # Returns:
    #   16-bit CRC value
    proc calculate {data} {
        variable crcTable

        initTable

        set crc 0xFFFF
        binary scan $data c* bytes

        foreach byte $bytes {
            set byte [expr {$byte & 0xFF}]
            set index [expr {($crc ^ $byte) & 0xFF}]
            set crc [expr {($crc >> 8) ^ [lindex $crcTable $index]}]
        }

        return $crc
    }

    # Calculate CRC and append to data (little-endian)
    # Args:
    #   data - binary string
    # Returns:
    #   binary string with CRC appended
    proc append {data} {
        set crc [calculate $data]
        set crcLo [expr {$crc & 0xFF}]
        set crcHi [expr {($crc >> 8) & 0xFF}]
        return "${data}[binary format cc $crcLo $crcHi]"
    }

    # Verify CRC of received data
    # Args:
    #   data - binary string with CRC
    # Returns:
    #   1 if valid, 0 if invalid
    proc verify {data} {
        set len [string length $data]
        if {$len < 3} {
            return 0
        }

        set payload [string range $data 0 end-2]
        set receivedCrc [string range $data end-1 end]

        binary scan $receivedCrc cc crcLo crcHi
        set crcLo [expr {$crcLo & 0xFF}]
        set crcHi [expr {$crcHi & 0xFF}]
        set received [expr {($crcHi << 8) | $crcLo}]

        set calculated [calculate $payload]

        return [expr {$received == $calculated}]
    }

    # Strip CRC from data after verification
    # Args:
    #   data - binary string with CRC
    # Returns:
    #   binary string without CRC, or empty string if CRC invalid
    proc strip {data} {
        if {![verify $data]} {
            return ""
        }
        return [string range $data 0 end-2]
    }
}
