#!/usr/bin/env tclsh
#
# batch_operations.tcl - Modbus Batch Operations Example
#
# This example demonstrates advanced data operations including
# batch reads, 32-bit values, and string handling.
# Usage: tclsh batch_operations.tcl ?host? ?port?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Configuration
set host [lindex $argv 0]
set port [lindex $argv 1]

if {$host eq ""} { set host "localhost" }
if {$port eq ""} { set port 5020 }

puts "Modbus Batch Operations Example"
puts "================================"
puts ""

# Connect
puts "Connecting to $host:$port..."
if {[catch {
    set client [modbus::connectTcp $host $port]
} err]} {
    puts "Connection failed: $err"
    exit 1
}
puts "Connected!\n"

try {
    # =========================================
    # Batch Read Example
    # =========================================
    puts "=== Batch Read ==="
    puts "Reading multiple ranges in a single operation..."
    puts ""

    set data [modbus::client::batchRead $client {
        {holding 0 5 "config_regs"}
        {holding 10 5 "status_regs"}
        {input 0 4 "sensor_data"}
        {coils 0 8 "outputs"}
    }]

    puts "Config Registers (0-4): [dict get $data config_regs]"
    puts "Status Registers (10-14): [dict get $data status_regs]"
    puts "Sensor Data (inputs 0-3): [dict get $data sensor_data]"
    puts "Output Coils (0-7): [dict get $data outputs]"
    puts ""

    # =========================================
    # 32-bit Integer Operations
    # =========================================
    puts "=== 32-bit Integer Operations ==="

    # Write a 32-bit value to registers 50-51
    set bigValue 0x12345678
    puts "Writing 32-bit value $bigValue (0x[format %08X $bigValue]) to registers 50-51..."
    modbus::client::writeUint32 $client 50 $bigValue

    # Read it back
    set readValue [modbus::client::readUint32 $client 50]
    puts "Read back: $readValue (0x[format %08X $readValue])"
    puts ""

    # Signed 32-bit
    puts "Writing signed 32-bit value -123456..."
    modbus::client::writeUint32 $client 52 [expr {-123456 & 0xFFFFFFFF}]
    set signedValue [modbus::client::readInt32 $client 52]
    puts "Read back signed: $signedValue"
    puts ""

    # =========================================
    # 32-bit Float Operations
    # =========================================
    puts "=== 32-bit Float Operations ==="

    set floatValues {3.14159 -273.15 1.23e6 0.000001}

    foreach fval $floatValues {
        set addr 60
        puts "Writing float $fval..."
        modbus::client::writeFloat32 $client $addr $fval
        set readFloat [modbus::client::readFloat32 $client $addr]
        puts "  Read back: $readFloat"
    }
    puts ""

    # =========================================
    # String Operations
    # =========================================
    puts "=== String Operations ==="

    set testString "Hello Modbus!"
    set strAddr 100
    set maxLen 20

    puts "Writing string \"$testString\" to registers $strAddr (max $maxLen chars)..."
    modbus::client::writeString $client $strAddr $testString $maxLen

    puts "Reading string back..."
    set readString [modbus::client::readString $client $strAddr $maxLen]
    puts "Read: \"$readString\""
    puts ""

    # =========================================
    # Mask Write Register
    # =========================================
    puts "=== Mask Write Register ==="

    # First, set register 200 to a known value
    modbus::writeSingleRegister $client 200 0x00FF
    puts "Initial value of register 200: 0x[format %04X [modbus::client::readHoldingRegister $client 200]]"

    # Set bit 8 using mask write
    # AND mask: 0xFFFF (keep all bits)
    # OR mask: 0x0100 (set bit 8)
    puts "Setting bit 8..."
    modbus::client::maskWriteRegister $client 200 0xFFFF 0x0100
    puts "After setting bit 8: 0x[format %04X [modbus::client::readHoldingRegister $client 200]]"

    # Clear bit 0 using mask write
    # AND mask: 0xFFFE (clear bit 0)
    # OR mask: 0x0000 (don't set any bits)
    puts "Clearing bit 0..."
    modbus::client::maskWriteRegister $client 200 0xFFFE 0x0000
    puts "After clearing bit 0: 0x[format %04X [modbus::client::readHoldingRegister $client 200]]"
    puts ""

    # =========================================
    # Read/Write Multiple Registers
    # =========================================
    puts "=== Read/Write Multiple Registers (FC 0x17) ==="

    puts "Reading registers 0-4 while writing {9999, 8888, 7777} to registers 10-12..."
    set result [modbus::client::readWriteMultipleRegisters $client 0 5 10 {9999 8888 7777}]
    puts "Read values: $result"

    # Verify write
    set written [modbus::readHoldingRegisters $client 10 3]
    puts "Written values: $written"
    puts ""

    # =========================================
    # Working with Multiple Unit IDs
    # =========================================
    puts "=== Multiple Unit IDs ==="
    puts "Reading register 0 from units 1-3..."

    for {set unit 1} {$unit <= 3} {incr unit} {
        if {[catch {
            set value [modbus::client::readHoldingRegister $client 0 $unit]
            puts "  Unit $unit: $value"
        } err]} {
            puts "  Unit $unit: No response or error"
        }
    }
    puts ""

} on error {err} {
    puts "Error: $err"
} finally {
    puts "Disconnecting..."
    modbus::disconnect $client
    puts "Done."
}
