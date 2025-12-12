# server.tcl - Modbus server/slave implementation
#
# Part of the modbus package for Tcl
# Implements a Modbus server with configurable data model

namespace eval ::modbus::server {
    variable servers
    array set servers {}

    variable serverCounter 0

    # Data model storage
    # Each server has its own data model with:
    # - coils: bit array (read/write)
    # - discreteInputs: bit array (read-only)
    # - holdingRegisters: 16-bit array (read/write)
    # - inputRegisters: 16-bit array (read-only)

    # Create a new Modbus server data model
    # Args:
    #   ?options? - Configuration options
    # Returns:
    #   Server handle
    proc create {args} {
        variable servers
        variable serverCounter

        array set opts {
            coilsSize       65536
            discreteSize    65536
            holdingSize     65536
            inputSize       65536
            unitId          1
        }

        foreach {key value} $args {
            set key [string trimleft $key -]
            if {![info exists opts($key)]} {
                error "Unknown option: -$key"
            }
            set opts($key) $value
        }

        set handle "server[incr serverCounter]"

        # Initialize data model
        set coils [lrepeat $opts(coilsSize) 0]
        set discreteInputs [lrepeat $opts(discreteSize) 0]
        set holdingRegisters [lrepeat $opts(holdingSize) 0]
        set inputRegisters [lrepeat $opts(inputSize) 0]

        set servers($handle) [list \
            unitId $opts(unitId) \
            coils $coils \
            coilsSize $opts(coilsSize) \
            discreteInputs $discreteInputs \
            discreteSize $opts(discreteSize) \
            holdingRegisters $holdingRegisters \
            holdingSize $opts(holdingSize) \
            inputRegisters $inputRegisters \
            inputSize $opts(inputSize) \
            callbacks {} \
        ]

        return $handle
    }

    # Destroy server
    proc destroy {handle} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        unset servers($handle)
    }

    # Register callback for data changes
    # Callback signature: proc callback {handle type address value}
    proc onWrite {handle callback} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)
        lappend srv(callbacks) $callback
        set servers($handle) [array get srv]
    }

    # =========================================================================
    # Data Model Access (for user code)
    # =========================================================================

    # Set coil value
    proc setCoil {handle address value} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(coilsSize)} {
            error "Address out of range: $address"
        }

        set srv(coils) [lreplace $srv(coils) $address $address [expr {$value ? 1 : 0}]]
        set servers($handle) [array get srv]
    }

    # Get coil value
    proc getCoil {handle address} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(coilsSize)} {
            error "Address out of range: $address"
        }

        return [lindex $srv(coils) $address]
    }

    # Set multiple coils
    proc setCoils {handle startAddress values} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)
        set endAddress [expr {$startAddress + [llength $values] - 1}]

        if {$startAddress < 0 || $endAddress >= $srv(coilsSize)} {
            error "Address out of range"
        }

        set idx $startAddress
        foreach value $values {
            set srv(coils) [lreplace $srv(coils) $idx $idx [expr {$value ? 1 : 0}]]
            incr idx
        }

        set servers($handle) [array get srv]
    }

    # Set discrete input value
    proc setDiscreteInput {handle address value} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(discreteSize)} {
            error "Address out of range: $address"
        }

        set srv(discreteInputs) [lreplace $srv(discreteInputs) $address $address [expr {$value ? 1 : 0}]]
        set servers($handle) [array get srv]
    }

    # Get discrete input value
    proc getDiscreteInput {handle address} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(discreteSize)} {
            error "Address out of range: $address"
        }

        return [lindex $srv(discreteInputs) $address]
    }

    # Set holding register value
    proc setHoldingRegister {handle address value} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(holdingSize)} {
            error "Address out of range: $address"
        }

        set value [expr {$value & 0xFFFF}]
        set srv(holdingRegisters) [lreplace $srv(holdingRegisters) $address $address $value]
        set servers($handle) [array get srv]
    }

    # Get holding register value
    proc getHoldingRegister {handle address} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(holdingSize)} {
            error "Address out of range: $address"
        }

        return [lindex $srv(holdingRegisters) $address]
    }

    # Set multiple holding registers
    proc setHoldingRegisters {handle startAddress values} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)
        set endAddress [expr {$startAddress + [llength $values] - 1}]

        if {$startAddress < 0 || $endAddress >= $srv(holdingSize)} {
            error "Address out of range"
        }

        set idx $startAddress
        foreach value $values {
            set srv(holdingRegisters) [lreplace $srv(holdingRegisters) $idx $idx [expr {$value & 0xFFFF}]]
            incr idx
        }

        set servers($handle) [array get srv]
    }

    # Get multiple holding registers
    proc getHoldingRegisters {handle startAddress quantity} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)
        set endAddress [expr {$startAddress + $quantity - 1}]

        if {$startAddress < 0 || $endAddress >= $srv(holdingSize)} {
            error "Address out of range"
        }

        return [lrange $srv(holdingRegisters) $startAddress $endAddress]
    }

    # Set input register value
    proc setInputRegister {handle address value} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(inputSize)} {
            error "Address out of range: $address"
        }

        set value [expr {$value & 0xFFFF}]
        set srv(inputRegisters) [lreplace $srv(inputRegisters) $address $address $value]
        set servers($handle) [array get srv]
    }

    # Get input register value
    proc getInputRegister {handle address} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        if {$address < 0 || $address >= $srv(inputSize)} {
            error "Address out of range: $address"
        }

        return [lindex $srv(inputRegisters) $address]
    }

    # Set multiple input registers
    proc setInputRegisters {handle startAddress values} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)
        set endAddress [expr {$startAddress + [llength $values] - 1}]

        if {$startAddress < 0 || $endAddress >= $srv(inputSize)} {
            error "Address out of range"
        }

        set idx $startAddress
        foreach value $values {
            set srv(inputRegisters) [lreplace $srv(inputRegisters) $idx $idx [expr {$value & 0xFFFF}]]
            incr idx
        }

        set servers($handle) [array get srv]
    }

    # =========================================================================
    # PDU Processing (for transport layers)
    # =========================================================================

    # Process incoming PDU and generate response
    # Args:
    #   handle  - Server handle
    #   unitId  - Unit ID from request
    #   pdu     - Request PDU
    # Returns:
    #   Response PDU
    proc processRequest {handle unitId pdu} {
        variable servers

        if {![info exists servers($handle)]} {
            error "Invalid server handle: $handle"
        }

        array set srv $servers($handle)

        # Check unit ID (0 = broadcast, respond to own unit ID)
        if {$unitId != 0 && $unitId != $srv(unitId)} {
            return ""
        }

        # Parse function code
        binary scan $pdu c fc
        set fc [expr {$fc & 0xFF}]

        # Handle each function code
        switch -exact -- $fc {
            1 { return [handleReadCoils handle $pdu] }
            2 { return [handleReadDiscreteInputs handle $pdu] }
            3 { return [handleReadHoldingRegisters handle $pdu] }
            4 { return [handleReadInputRegisters handle $pdu] }
            5 { return [handleWriteSingleCoil handle $pdu] }
            6 { return [handleWriteSingleRegister handle $pdu] }
            15 { return [handleWriteMultipleCoils handle $pdu] }
            16 { return [handleWriteMultipleRegisters handle $pdu] }
            22 { return [handleMaskWriteRegister handle $pdu] }
            23 { return [handleReadWriteMultipleRegisters handle $pdu] }
            default {
                return [::modbus::protocol::buildException $fc 0x01]
            }
        }
    }

    # FC 0x01: Read Coils
    proc handleReadCoils {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc startAddr quantity
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]

        # Validate
        if {$quantity < 1 || $quantity > 2000} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(coilsSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        # Build response
        set byteCount [expr {($quantity + 7) / 8}]
        set data ""

        for {set i 0} {$i < $byteCount} {incr i} {
            set byte 0
            for {set bit 0} {$bit < 8} {incr bit} {
                set idx [expr {$startAddr + $i * 8 + $bit}]
                if {$idx < $startAddr + $quantity} {
                    if {[lindex $srv(coils) $idx]} {
                        set byte [expr {$byte | (1 << $bit)}]
                    }
                }
            }
            append data [binary format c $byte]
        }

        return [binary format cc $fc $byteCount]$data
    }

    # FC 0x02: Read Discrete Inputs
    proc handleReadDiscreteInputs {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc startAddr quantity
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]

        if {$quantity < 1 || $quantity > 2000} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(discreteSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set byteCount [expr {($quantity + 7) / 8}]
        set data ""

        for {set i 0} {$i < $byteCount} {incr i} {
            set byte 0
            for {set bit 0} {$bit < 8} {incr bit} {
                set idx [expr {$startAddr + $i * 8 + $bit}]
                if {$idx < $startAddr + $quantity} {
                    if {[lindex $srv(discreteInputs) $idx]} {
                        set byte [expr {$byte | (1 << $bit)}]
                    }
                }
            }
            append data [binary format c $byte]
        }

        return [binary format cc $fc $byteCount]$data
    }

    # FC 0x03: Read Holding Registers
    proc handleReadHoldingRegisters {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc startAddr quantity
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]

        if {$quantity < 1 || $quantity > 125} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(holdingSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set byteCount [expr {$quantity * 2}]
        set data ""

        for {set i 0} {$i < $quantity} {incr i} {
            set value [lindex $srv(holdingRegisters) [expr {$startAddr + $i}]]
            append data [binary format S $value]
        }

        return [binary format cc $fc $byteCount]$data
    }

    # FC 0x04: Read Input Registers
    proc handleReadInputRegisters {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc startAddr quantity
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]

        if {$quantity < 1 || $quantity > 125} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(inputSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set byteCount [expr {$quantity * 2}]
        set data ""

        for {set i 0} {$i < $quantity} {incr i} {
            set value [lindex $srv(inputRegisters) [expr {$startAddr + $i}]]
            append data [binary format S $value]
        }

        return [binary format cc $fc $byteCount]$data
    }

    # FC 0x05: Write Single Coil
    proc handleWriteSingleCoil {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc address value
        set address [expr {$address & 0xFFFF}]
        set value [expr {$value & 0xFFFF}]

        if {$address >= $srv(coilsSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        if {$value != 0x0000 && $value != 0xFF00} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set coilValue [expr {$value == 0xFF00 ? 1 : 0}]
        set srv(coils) [lreplace $srv(coils) $address $address $coilValue]
        set servers($handle) [array get srv]

        # Notify callbacks
        foreach cb $srv(callbacks) {
            catch {{*}$cb $handle coil $address $coilValue}
        }

        return $pdu
    }

    # FC 0x06: Write Single Register
    proc handleWriteSingleRegister {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSS fc address value
        set address [expr {$address & 0xFFFF}]
        set value [expr {$value & 0xFFFF}]

        if {$address >= $srv(holdingSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set srv(holdingRegisters) [lreplace $srv(holdingRegisters) $address $address $value]
        set servers($handle) [array get srv]

        foreach cb $srv(callbacks) {
            catch {{*}$cb $handle register $address $value}
        }

        return $pdu
    }

    # FC 0x0F: Write Multiple Coils
    proc handleWriteMultipleCoils {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSSc fc startAddr quantity byteCount
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]
        set byteCount [expr {$byteCount & 0xFF}]

        if {$quantity < 1 || $quantity > 1968} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(coilsSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set data [string range $pdu 6 end]

        for {set i 0} {$i < $quantity} {incr i} {
            set byteIdx [expr {$i / 8}]
            set bitIdx [expr {$i % 8}]
            binary scan [string index $data $byteIdx] c byte
            set byte [expr {$byte & 0xFF}]
            set value [expr {($byte >> $bitIdx) & 1}]
            set srv(coils) [lreplace $srv(coils) [expr {$startAddr + $i}] [expr {$startAddr + $i}] $value]
        }

        set servers($handle) [array get srv]

        foreach cb $srv(callbacks) {
            catch {{*}$cb $handle coils $startAddr $quantity}
        }

        return [binary format cSS $fc $startAddr $quantity]
    }

    # FC 0x10: Write Multiple Registers
    proc handleWriteMultipleRegisters {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSSc fc startAddr quantity byteCount
        set startAddr [expr {$startAddr & 0xFFFF}]
        set quantity [expr {$quantity & 0xFFFF}]
        set byteCount [expr {$byteCount & 0xFF}]

        if {$quantity < 1 || $quantity > 123} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        set endAddr [expr {$startAddr + $quantity - 1}]
        if {$endAddr >= $srv(holdingSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set data [string range $pdu 6 end]

        for {set i 0} {$i < $quantity} {incr i} {
            binary scan [string range $data [expr {$i * 2}] [expr {$i * 2 + 1}]] S value
            set value [expr {$value & 0xFFFF}]
            set srv(holdingRegisters) [lreplace $srv(holdingRegisters) [expr {$startAddr + $i}] [expr {$startAddr + $i}] $value]
        }

        set servers($handle) [array get srv]

        foreach cb $srv(callbacks) {
            catch {{*}$cb $handle registers $startAddr $quantity}
        }

        return [binary format cSS $fc $startAddr $quantity]
    }

    # FC 0x16: Mask Write Register
    proc handleMaskWriteRegister {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSSS fc address andMask orMask
        set address [expr {$address & 0xFFFF}]
        set andMask [expr {$andMask & 0xFFFF}]
        set orMask [expr {$orMask & 0xFFFF}]

        if {$address >= $srv(holdingSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        set currentValue [lindex $srv(holdingRegisters) $address]
        set newValue [expr {($currentValue & $andMask) | ($orMask & (~$andMask & 0xFFFF))}]
        set srv(holdingRegisters) [lreplace $srv(holdingRegisters) $address $address $newValue]
        set servers($handle) [array get srv]

        return $pdu
    }

    # FC 0x17: Read/Write Multiple Registers
    proc handleReadWriteMultipleRegisters {handleVar pdu} {
        upvar $handleVar handle
        variable servers
        array set srv $servers($handle)

        binary scan $pdu cSSSSc fc readAddr readQty writeAddr writeQty byteCount
        set readAddr [expr {$readAddr & 0xFFFF}]
        set readQty [expr {$readQty & 0xFFFF}]
        set writeAddr [expr {$writeAddr & 0xFFFF}]
        set writeQty [expr {$writeQty & 0xFFFF}]
        set byteCount [expr {$byteCount & 0xFF}]

        # Validate
        if {$readQty < 1 || $readQty > 125 || $writeQty < 1 || $writeQty > 121} {
            return [::modbus::protocol::buildException $fc 0x03]
        }

        if {[expr {$readAddr + $readQty - 1}] >= $srv(holdingSize) ||
            [expr {$writeAddr + $writeQty - 1}] >= $srv(holdingSize)} {
            return [::modbus::protocol::buildException $fc 0x02]
        }

        # Write first
        set data [string range $pdu 10 end]
        for {set i 0} {$i < $writeQty} {incr i} {
            binary scan [string range $data [expr {$i * 2}] [expr {$i * 2 + 1}]] S value
            set value [expr {$value & 0xFFFF}]
            set srv(holdingRegisters) [lreplace $srv(holdingRegisters) [expr {$writeAddr + $i}] [expr {$writeAddr + $i}] $value]
        }
        set servers($handle) [array get srv]

        # Then read
        set respByteCount [expr {$readQty * 2}]
        set respData ""
        for {set i 0} {$i < $readQty} {incr i} {
            set value [lindex $srv(holdingRegisters) [expr {$readAddr + $i}]]
            append respData [binary format S $value]
        }

        return [binary format cc $fc $respByteCount]$respData
    }
}
