#!/usr/bin/env tclsh
#
# tcp_client.tcl - Modbus TCP Client Example
#
# This example demonstrates basic Modbus TCP client operations.
# Usage: tclsh tcp_client.tcl ?host? ?port?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Configuration
set host [lindex $argv 0]
set port [lindex $argv 1]

if {$host eq ""} {
    set host "localhost"
}
if {$port eq ""} {
    set port 502
}

puts "Modbus TCP Client Example"
puts "========================="
puts "Connecting to $host:$port..."

# Connect to server
if {[catch {
    set client [modbus::connectTcp $host $port -timeout 5000]
} err]} {
    puts "Connection failed: $err"
    exit 1
}

puts "Connected successfully!\n"

# Example operations
try {
    # Read holding registers
    puts "Reading holding registers 0-9..."
    set regs [modbus::readHoldingRegisters $client 0 10]
    puts "Values: $regs"
    puts ""

    # Read input registers
    puts "Reading input registers 0-4..."
    set inputs [modbus::readInputRegisters $client 0 5]
    puts "Values: $inputs"
    puts ""

    # Read coils
    puts "Reading coils 0-15..."
    set coils [modbus::readCoils $client 0 16]
    puts "Values: $coils"
    puts ""

    # Write single register
    puts "Writing value 12345 to register 0..."
    modbus::writeSingleRegister $client 0 12345
    puts "Write successful"
    puts ""

    # Verify write
    puts "Verifying write..."
    set value [modbus::client::readHoldingRegister $client 0]
    puts "Register 0 = $value"
    puts ""

    # Write single coil
    puts "Setting coil 0 to ON..."
    modbus::writeSingleCoil $client 0 1
    puts "Coil set"
    puts ""

    # Write multiple registers
    puts "Writing values {100, 200, 300} to registers 10-12..."
    modbus::writeMultipleRegisters $client 10 {100 200 300}
    puts "Write successful"
    puts ""

    # Read back
    set regs [modbus::readHoldingRegisters $client 10 3]
    puts "Registers 10-12: $regs"
    puts ""

    # Write multiple coils
    puts "Writing coils 8-15..."
    modbus::writeMultipleCoils $client 8 {1 0 1 1 0 0 1 0}
    puts "Coils written"
    puts ""

    # 32-bit operations (if supported)
    puts "Writing 32-bit float 123.456 to registers 20-21..."
    modbus::client::writeFloat32 $client 20 123.456
    set floatVal [modbus::client::readFloat32 $client 20]
    puts "Read back: $floatVal"

} on error {err} {
    puts "Error during operations: $err"
} finally {
    # Disconnect
    puts "\nDisconnecting..."
    modbus::disconnect $client
    puts "Done."
}
