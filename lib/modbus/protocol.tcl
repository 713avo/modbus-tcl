# protocol.tcl - Modbus protocol definitions and PDU handling
#
# Part of the modbus package for Tcl
# Defines function codes, exception codes, and PDU construction

namespace eval ::modbus::protocol {
    # Modbus Function Codes
    variable FC_READ_COILS              0x01
    variable FC_READ_DISCRETE_INPUTS    0x02
    variable FC_READ_HOLDING_REGISTERS  0x03
    variable FC_READ_INPUT_REGISTERS    0x04
    variable FC_WRITE_SINGLE_COIL       0x05
    variable FC_WRITE_SINGLE_REGISTER   0x06
    variable FC_READ_EXCEPTION_STATUS   0x07
    variable FC_DIAGNOSTICS             0x08
    variable FC_GET_COMM_EVENT_COUNTER  0x0B
    variable FC_GET_COMM_EVENT_LOG      0x0C
    variable FC_WRITE_MULTIPLE_COILS    0x0F
    variable FC_WRITE_MULTIPLE_REGISTERS 0x10
    variable FC_REPORT_SERVER_ID        0x11
    variable FC_READ_FILE_RECORD        0x14
    variable FC_WRITE_FILE_RECORD       0x15
    variable FC_MASK_WRITE_REGISTER     0x16
    variable FC_READ_WRITE_MULTIPLE_REGISTERS 0x17
    variable FC_READ_FIFO_QUEUE         0x18
    variable FC_ENCAPSULATED_INTERFACE  0x2B

    # Modbus Exception Codes
    variable EX_ILLEGAL_FUNCTION        0x01
    variable EX_ILLEGAL_DATA_ADDRESS    0x02
    variable EX_ILLEGAL_DATA_VALUE      0x03
    variable EX_SERVER_DEVICE_FAILURE   0x04
    variable EX_ACKNOWLEDGE             0x05
    variable EX_SERVER_DEVICE_BUSY      0x06
    variable EX_MEMORY_PARITY_ERROR     0x08
    variable EX_GATEWAY_PATH_UNAVAILABLE 0x0A
    variable EX_GATEWAY_TARGET_FAILED   0x0B

    # Exception code names for error messages
    variable exceptionNames
    array set exceptionNames {
        0x01 "Illegal Function"
        0x02 "Illegal Data Address"
        0x03 "Illegal Data Value"
        0x04 "Server Device Failure"
        0x05 "Acknowledge"
        0x06 "Server Device Busy"
        0x08 "Memory Parity Error"
        0x0A "Gateway Path Unavailable"
        0x0B "Gateway Target Device Failed to Respond"
    }

    # Function code names
    variable functionNames
    array set functionNames {
        0x01 "Read Coils"
        0x02 "Read Discrete Inputs"
        0x03 "Read Holding Registers"
        0x04 "Read Input Registers"
        0x05 "Write Single Coil"
        0x06 "Write Single Register"
        0x07 "Read Exception Status"
        0x08 "Diagnostics"
        0x0B "Get Comm Event Counter"
        0x0C "Get Comm Event Log"
        0x0F "Write Multiple Coils"
        0x10 "Write Multiple Registers"
        0x11 "Report Server ID"
        0x14 "Read File Record"
        0x15 "Write File Record"
        0x16 "Mask Write Register"
        0x17 "Read/Write Multiple Registers"
        0x18 "Read FIFO Queue"
        0x2B "Encapsulated Interface Transport"
    }

    # Get exception name from code
    proc getExceptionName {code} {
        variable exceptionNames
        if {[info exists exceptionNames($code)]} {
            return $exceptionNames($code)
        }
        return "Unknown Exception (0x[format %02X $code])"
    }

    # Get function name from code
    proc getFunctionName {code} {
        variable functionNames
        set code [expr {$code & 0x7F}]
        if {[info exists functionNames($code)]} {
            return $functionNames($code)
        }
        return "Unknown Function (0x[format %02X $code])"
    }

    # Check if response indicates an exception
    proc isException {functionCode} {
        return [expr {($functionCode & 0x80) != 0}]
    }

    # Build PDU for Read Coils (FC 0x01)
    proc buildReadCoils {startAddress quantity} {
        variable FC_READ_COILS
        if {$quantity < 1 || $quantity > 2000} {
            error "Quantity must be between 1 and 2000"
        }
        return [binary format cSS $FC_READ_COILS $startAddress $quantity]
    }

    # Build PDU for Read Discrete Inputs (FC 0x02)
    proc buildReadDiscreteInputs {startAddress quantity} {
        variable FC_READ_DISCRETE_INPUTS
        if {$quantity < 1 || $quantity > 2000} {
            error "Quantity must be between 1 and 2000"
        }
        return [binary format cSS $FC_READ_DISCRETE_INPUTS $startAddress $quantity]
    }

    # Build PDU for Read Holding Registers (FC 0x03)
    proc buildReadHoldingRegisters {startAddress quantity} {
        variable FC_READ_HOLDING_REGISTERS
        if {$quantity < 1 || $quantity > 125} {
            error "Quantity must be between 1 and 125"
        }
        return [binary format cSS $FC_READ_HOLDING_REGISTERS $startAddress $quantity]
    }

    # Build PDU for Read Input Registers (FC 0x04)
    proc buildReadInputRegisters {startAddress quantity} {
        variable FC_READ_INPUT_REGISTERS
        if {$quantity < 1 || $quantity > 125} {
            error "Quantity must be between 1 and 125"
        }
        return [binary format cSS $FC_READ_INPUT_REGISTERS $startAddress $quantity]
    }

    # Build PDU for Write Single Coil (FC 0x05)
    proc buildWriteSingleCoil {address value} {
        variable FC_WRITE_SINGLE_COIL
        if {$value} {
            set outputValue 0xFF00
        } else {
            set outputValue 0x0000
        }
        return [binary format cSS $FC_WRITE_SINGLE_COIL $address $outputValue]
    }

    # Build PDU for Write Single Register (FC 0x06)
    proc buildWriteSingleRegister {address value} {
        variable FC_WRITE_SINGLE_REGISTER
        return [binary format cSS $FC_WRITE_SINGLE_REGISTER $address $value]
    }

    # Build PDU for Write Multiple Coils (FC 0x0F)
    proc buildWriteMultipleCoils {startAddress values} {
        variable FC_WRITE_MULTIPLE_COILS
        set quantity [llength $values]
        if {$quantity < 1 || $quantity > 1968} {
            error "Quantity must be between 1 and 1968"
        }

        set byteCount [expr {($quantity + 7) / 8}]
        set coilData ""

        for {set i 0} {$i < $byteCount} {incr i} {
            set byte 0
            for {set bit 0} {$bit < 8} {incr bit} {
                set idx [expr {$i * 8 + $bit}]
                if {$idx < $quantity && [lindex $values $idx]} {
                    set byte [expr {$byte | (1 << $bit)}]
                }
            }
            append coilData [binary format c $byte]
        }

        return [binary format cSSc $FC_WRITE_MULTIPLE_COILS $startAddress $quantity $byteCount]$coilData
    }

    # Build PDU for Write Multiple Registers (FC 0x10)
    proc buildWriteMultipleRegisters {startAddress values} {
        variable FC_WRITE_MULTIPLE_REGISTERS
        set quantity [llength $values]
        if {$quantity < 1 || $quantity > 123} {
            error "Quantity must be between 1 and 123"
        }

        set byteCount [expr {$quantity * 2}]
        set regData ""

        foreach value $values {
            append regData [binary format S $value]
        }

        return [binary format cSSc $FC_WRITE_MULTIPLE_REGISTERS $startAddress $quantity $byteCount]$regData
    }

    # Build PDU for Mask Write Register (FC 0x16)
    proc buildMaskWriteRegister {address andMask orMask} {
        variable FC_MASK_WRITE_REGISTER
        return [binary format cSSS $FC_MASK_WRITE_REGISTER $address $andMask $orMask]
    }

    # Build PDU for Read/Write Multiple Registers (FC 0x17)
    proc buildReadWriteMultipleRegisters {readAddress readQuantity writeAddress writeValues} {
        variable FC_READ_WRITE_MULTIPLE_REGISTERS
        if {$readQuantity < 1 || $readQuantity > 125} {
            error "Read quantity must be between 1 and 125"
        }
        set writeQuantity [llength $writeValues]
        if {$writeQuantity < 1 || $writeQuantity > 121} {
            error "Write quantity must be between 1 and 121"
        }

        set byteCount [expr {$writeQuantity * 2}]
        set regData ""
        foreach value $writeValues {
            append regData [binary format S $value]
        }

        return [binary format cSSSSc $FC_READ_WRITE_MULTIPLE_REGISTERS \
            $readAddress $readQuantity $writeAddress $writeQuantity $byteCount]$regData
    }

    # Parse response for Read Coils/Discrete Inputs (FC 0x01, 0x02)
    proc parseReadBits {pdu quantity} {
        binary scan $pdu cc fc byteCount
        set byteCount [expr {$byteCount & 0xFF}]

        set data [string range $pdu 2 end]
        set bits [list]

        for {set i 0} {$i < $quantity} {incr i} {
            set byteIdx [expr {$i / 8}]
            set bitIdx [expr {$i % 8}]
            binary scan [string index $data $byteIdx] c byte
            set byte [expr {$byte & 0xFF}]
            lappend bits [expr {($byte >> $bitIdx) & 1}]
        }

        return $bits
    }

    # Parse response for Read Registers (FC 0x03, 0x04)
    proc parseReadRegisters {pdu} {
        binary scan $pdu cc fc byteCount
        set byteCount [expr {$byteCount & 0xFF}]

        set data [string range $pdu 2 end]
        set registers [list]

        set regCount [expr {$byteCount / 2}]
        for {set i 0} {$i < $regCount} {incr i} {
            binary scan [string range $data [expr {$i * 2}] [expr {$i * 2 + 1}]] S value
            lappend registers [expr {$value & 0xFFFF}]
        }

        return $registers
    }

    # Parse Write Single Coil/Register response (FC 0x05, 0x06)
    proc parseWriteSingle {pdu} {
        binary scan $pdu cSS fc address value
        return [list address [expr {$address & 0xFFFF}] value [expr {$value & 0xFFFF}]]
    }

    # Parse Write Multiple response (FC 0x0F, 0x10)
    proc parseWriteMultiple {pdu} {
        binary scan $pdu cSS fc address quantity
        return [list address [expr {$address & 0xFFFF}] quantity [expr {$quantity & 0xFFFF}]]
    }

    # Parse Mask Write Register response (FC 0x16)
    proc parseMaskWriteRegister {pdu} {
        binary scan $pdu cSSS fc address andMask orMask
        return [list address [expr {$address & 0xFFFF}] \
                     andMask [expr {$andMask & 0xFFFF}] \
                     orMask [expr {$orMask & 0xFFFF}]]
    }

    # Parse exception response
    proc parseException {pdu} {
        binary scan $pdu cc fc exceptionCode
        set fc [expr {$fc & 0x7F}]
        set exceptionCode [expr {$exceptionCode & 0xFF}]
        return [list functionCode $fc exceptionCode $exceptionCode \
                     message [getExceptionName $exceptionCode]]
    }

    # Build exception response PDU
    proc buildException {functionCode exceptionCode} {
        set errorFC [expr {$functionCode | 0x80}]
        return [binary format cc $errorFC $exceptionCode]
    }
}
