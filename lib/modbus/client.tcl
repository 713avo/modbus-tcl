# client.tcl - High-level Modbus client API
#
# Part of the modbus package for Tcl
# Provides a unified interface for Modbus communication

namespace eval ::modbus::client {
    variable clients
    array set clients {}

    variable clientCounter 0

    # Create a new Modbus client
    # Args:
    #   transport - Transport type: "tcp", "rtu", or "ascii"
    #   args      - Transport-specific arguments
    # Returns:
    #   Client handle
    proc create {transport args} {
        variable clients
        variable clientCounter

        set handle "modbus[incr clientCounter]"

        switch -exact -- $transport {
            tcp {
                # Args: host ?port? ?options...?
                set transportHandle [::modbus::tcp::connect {*}$args]
                set transportType tcp
            }
            rtu {
                # Args: port ?options...?
                set transportHandle [::modbus::rtu::open {*}$args]
                set transportType rtu
            }
            ascii {
                # Args: port ?options...?
                set transportHandle [::modbus::ascii::open {*}$args]
                set transportType ascii
            }
            default {
                error "Unknown transport type: $transport. Use tcp, rtu, or ascii"
            }
        }

        set clients($handle) [list \
            transport $transportType \
            transportHandle $transportHandle \
            unitId 1 \
        ]

        return $handle
    }

    # Close and destroy client
    proc destroy {handle} {
        variable clients

        if {![info exists clients($handle)]} {
            error "Invalid client handle: $handle"
        }

        array set cl $clients($handle)

        switch -exact -- $cl(transport) {
            tcp {
                ::modbus::tcp::disconnect $cl(transportHandle)
            }
            rtu {
                ::modbus::rtu::close $cl(transportHandle)
            }
            ascii {
                ::modbus::ascii::close $cl(transportHandle)
            }
        }

        unset clients($handle)
    }

    # Set default unit ID for subsequent operations
    proc setUnitId {handle unitId} {
        variable clients

        if {![info exists clients($handle)]} {
            error "Invalid client handle: $handle"
        }

        array set cl $clients($handle)
        set cl(unitId) $unitId
        set clients($handle) [array get cl]
    }

    # Get current unit ID
    proc getUnitId {handle} {
        variable clients

        if {![info exists clients($handle)]} {
            error "Invalid client handle: $handle"
        }

        array set cl $clients($handle)
        return $cl(unitId)
    }

    # Internal: Execute a transaction
    proc transaction {handle pdu {unitId ""}} {
        variable clients

        if {![info exists clients($handle)]} {
            error "Invalid client handle: $handle"
        }

        array set cl $clients($handle)

        if {$unitId eq ""} {
            set unitId $cl(unitId)
        }

        switch -exact -- $cl(transport) {
            tcp {
                set response [::modbus::tcp::transaction $cl(transportHandle) $unitId $pdu]
            }
            rtu {
                set response [::modbus::rtu::transaction $cl(transportHandle) $unitId $pdu]
            }
            ascii {
                set response [::modbus::ascii::transaction $cl(transportHandle) $unitId $pdu]
            }
        }

        # Check for exception
        binary scan $response c fc
        set fc [expr {$fc & 0xFF}]

        if {[::modbus::protocol::isException $fc]} {
            set ex [::modbus::protocol::parseException $response]
            error "Modbus exception: [dict get $ex message] (code [dict get $ex exceptionCode])"
        }

        return $response
    }

    # =========================================================================
    # Modbus Function Code Implementations
    # =========================================================================

    # FC 0x01: Read Coils
    # Read the status of 1 to 2000 coils
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   quantity     - Number of coils to read (1-2000)
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   List of boolean values (0 or 1)
    proc readCoils {handle startAddress quantity {unitId ""}} {
        set pdu [::modbus::protocol::buildReadCoils $startAddress $quantity]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseReadBits $response $quantity]
    }

    # FC 0x02: Read Discrete Inputs
    # Read the status of 1 to 2000 discrete inputs
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   quantity     - Number of inputs to read (1-2000)
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   List of boolean values (0 or 1)
    proc readDiscreteInputs {handle startAddress quantity {unitId ""}} {
        set pdu [::modbus::protocol::buildReadDiscreteInputs $startAddress $quantity]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseReadBits $response $quantity]
    }

    # FC 0x03: Read Holding Registers
    # Read the contents of 1 to 125 holding registers
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   quantity     - Number of registers to read (1-125)
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   List of 16-bit register values
    proc readHoldingRegisters {handle startAddress quantity {unitId ""}} {
        set pdu [::modbus::protocol::buildReadHoldingRegisters $startAddress $quantity]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseReadRegisters $response]
    }

    # FC 0x04: Read Input Registers
    # Read the contents of 1 to 125 input registers
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   quantity     - Number of registers to read (1-125)
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   List of 16-bit register values
    proc readInputRegisters {handle startAddress quantity {unitId ""}} {
        set pdu [::modbus::protocol::buildReadInputRegisters $startAddress $quantity]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseReadRegisters $response]
    }

    # FC 0x05: Write Single Coil
    # Write a single coil to ON or OFF
    # Args:
    #   handle  - Client handle
    #   address - Coil address (0-65535)
    #   value   - Boolean value (true/false, 1/0)
    #   ?unitId? - Optional unit ID
    # Returns:
    #   Dict with address and value
    proc writeSingleCoil {handle address value {unitId ""}} {
        set pdu [::modbus::protocol::buildWriteSingleCoil $address $value]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseWriteSingle $response]
    }

    # FC 0x06: Write Single Register
    # Write a single holding register
    # Args:
    #   handle  - Client handle
    #   address - Register address (0-65535)
    #   value   - 16-bit value (0-65535)
    #   ?unitId? - Optional unit ID
    # Returns:
    #   Dict with address and value
    proc writeSingleRegister {handle address value {unitId ""}} {
        set pdu [::modbus::protocol::buildWriteSingleRegister $address $value]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseWriteSingle $response]
    }

    # FC 0x0F: Write Multiple Coils
    # Write multiple coils
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   values       - List of boolean values
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   Dict with address and quantity
    proc writeMultipleCoils {handle startAddress values {unitId ""}} {
        set pdu [::modbus::protocol::buildWriteMultipleCoils $startAddress $values]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseWriteMultiple $response]
    }

    # FC 0x10: Write Multiple Registers
    # Write multiple holding registers
    # Args:
    #   handle       - Client handle
    #   startAddress - Starting address (0-65535)
    #   values       - List of 16-bit values
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   Dict with address and quantity
    proc writeMultipleRegisters {handle startAddress values {unitId ""}} {
        set pdu [::modbus::protocol::buildWriteMultipleRegisters $startAddress $values]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseWriteMultiple $response]
    }

    # FC 0x16: Mask Write Register
    # Modify the contents of a register using AND and OR masks
    # Result = (CurrentValue AND andMask) OR (orMask AND (NOT andMask))
    # Args:
    #   handle  - Client handle
    #   address - Register address (0-65535)
    #   andMask - AND mask (16-bit)
    #   orMask  - OR mask (16-bit)
    #   ?unitId? - Optional unit ID
    # Returns:
    #   Dict with address, andMask, orMask
    proc maskWriteRegister {handle address andMask orMask {unitId ""}} {
        set pdu [::modbus::protocol::buildMaskWriteRegister $address $andMask $orMask]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseMaskWriteRegister $response]
    }

    # FC 0x17: Read/Write Multiple Registers
    # Read and write registers in a single transaction
    # Args:
    #   handle       - Client handle
    #   readAddress  - Starting read address
    #   readQuantity - Number of registers to read (1-125)
    #   writeAddress - Starting write address
    #   writeValues  - List of values to write (1-121)
    #   ?unitId?     - Optional unit ID
    # Returns:
    #   List of read register values
    proc readWriteMultipleRegisters {handle readAddress readQuantity writeAddress writeValues {unitId ""}} {
        set pdu [::modbus::protocol::buildReadWriteMultipleRegisters \
            $readAddress $readQuantity $writeAddress $writeValues]
        set response [transaction $handle $pdu $unitId]
        return [::modbus::protocol::parseReadRegisters $response]
    }

    # =========================================================================
    # Convenience Functions
    # =========================================================================

    # Read a single coil
    proc readCoil {handle address {unitId ""}} {
        set result [readCoils $handle $address 1 $unitId]
        return [lindex $result 0]
    }

    # Read a single discrete input
    proc readDiscreteInput {handle address {unitId ""}} {
        set result [readDiscreteInputs $handle $address 1 $unitId]
        return [lindex $result 0]
    }

    # Read a single holding register
    proc readHoldingRegister {handle address {unitId ""}} {
        set result [readHoldingRegisters $handle $address 1 $unitId]
        return [lindex $result 0]
    }

    # Read a single input register
    proc readInputRegister {handle address {unitId ""}} {
        set result [readInputRegisters $handle $address 1 $unitId]
        return [lindex $result 0]
    }

    # Read 32-bit value from two consecutive registers (big-endian)
    proc readUint32 {handle address {unitId ""}} {
        set regs [readHoldingRegisters $handle $address 2 $unitId]
        return [expr {([lindex $regs 0] << 16) | [lindex $regs 1]}]
    }

    # Read 32-bit signed value from two consecutive registers
    proc readInt32 {handle address {unitId ""}} {
        set value [readUint32 $handle $address $unitId]
        if {$value >= 0x80000000} {
            set value [expr {$value - 0x100000000}]
        }
        return $value
    }

    # Read 32-bit float from two consecutive registers (IEEE 754)
    proc readFloat32 {handle address {unitId ""}} {
        set regs [readHoldingRegisters $handle $address 2 $unitId]
        set bytes [binary format SS [lindex $regs 0] [lindex $regs 1]]
        binary scan $bytes R value
        return $value
    }

    # Write 32-bit value to two consecutive registers (big-endian)
    proc writeUint32 {handle address value {unitId ""}} {
        set hi [expr {($value >> 16) & 0xFFFF}]
        set lo [expr {$value & 0xFFFF}]
        return [writeMultipleRegisters $handle $address [list $hi $lo] $unitId]
    }

    # Write 32-bit float to two consecutive registers (IEEE 754)
    proc writeFloat32 {handle address value {unitId ""}} {
        set bytes [binary format R $value]
        binary scan $bytes SS hi lo
        set hi [expr {$hi & 0xFFFF}]
        set lo [expr {$lo & 0xFFFF}]
        return [writeMultipleRegisters $handle $address [list $hi $lo] $unitId]
    }

    # Read string from consecutive registers
    proc readString {handle address length {unitId ""}} {
        set numRegs [expr {($length + 1) / 2}]
        set regs [readHoldingRegisters $handle $address $numRegs $unitId]

        set result ""
        foreach reg $regs {
            append result [binary format S $reg]
        }

        # Trim to requested length and remove nulls
        set result [string range $result 0 [expr {$length - 1}]]
        set result [string trimright $result "\x00"]

        return $result
    }

    # Write string to consecutive registers
    proc writeString {handle address str maxLength {unitId ""}} {
        # Pad or truncate string
        set str [string range $str 0 [expr {$maxLength - 1}]]
        set padLen [expr {$maxLength - [string length $str]}]
        if {$padLen > 0} {
            append str [string repeat "\x00" $padLen]
        }

        # Ensure even length
        if {[string length $str] % 2 != 0} {
            append str "\x00"
        }

        # Convert to register values
        set values [list]
        for {set i 0} {$i < [string length $str]} {incr i 2} {
            binary scan [string range $str $i [expr {$i + 1}]] S value
            lappend values [expr {$value & 0xFFFF}]
        }

        return [writeMultipleRegisters $handle $address $values $unitId]
    }

    # Batch read multiple address ranges
    proc batchRead {handle ranges {unitId ""}} {
        set results [dict create]

        foreach range $ranges {
            set type [lindex $range 0]
            set addr [lindex $range 1]
            set qty [lindex $range 2]
            set name [lindex $range 3]

            switch -exact -- $type {
                coils {
                    set data [readCoils $handle $addr $qty $unitId]
                }
                discrete {
                    set data [readDiscreteInputs $handle $addr $qty $unitId]
                }
                holding {
                    set data [readHoldingRegisters $handle $addr $qty $unitId]
                }
                input {
                    set data [readInputRegisters $handle $addr $qty $unitId]
                }
            }

            if {$name ne ""} {
                dict set results $name $data
            } else {
                dict set results "${type}:${addr}" $data
            }
        }

        return $results
    }
}
