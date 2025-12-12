#!/usr/bin/env tclsh
#
# rtu_client.tcl - Modbus RTU Client Example
#
# This example demonstrates Modbus RTU communication over serial port.
# Usage: tclsh rtu_client.tcl ?port? ?unitId?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Configuration
set serialPort [lindex $argv 0]
set unitId [lindex $argv 1]

if {$serialPort eq ""} {
    set serialPort "/dev/ttyUSB0"
}
if {$unitId eq ""} {
    set unitId 1
}

puts "Modbus RTU Client Example"
puts "========================="
puts "Serial Port: $serialPort"
puts "Unit ID: $unitId"
puts ""

# Connect to serial port
puts "Opening serial port..."
if {[catch {
    set client [modbus::connectRtu $serialPort \
        -baudrate 9600 \
        -databits 8 \
        -parity none \
        -stopbits 1 \
        -timeout 1000 \
        -retries 3]
} err]} {
    puts "Failed to open serial port: $err"
    puts ""
    puts "Common issues:"
    puts "  - Port does not exist"
    puts "  - Insufficient permissions (try: sudo chmod 666 $serialPort)"
    puts "  - Port in use by another application"
    exit 1
}

# Set unit ID
modbus::setUnitId $client $unitId

puts "Serial port opened successfully!\n"

# Example operations
try {
    # Read holding registers
    puts "Reading holding registers 0-9 from unit $unitId..."
    set regs [modbus::readHoldingRegisters $client 0 10]
    puts "Values: $regs"
    puts ""

    # Read coils
    puts "Reading coils 0-7..."
    set coils [modbus::readCoils $client 0 8]
    puts "Coils: $coils"
    puts ""

    # Read discrete inputs
    puts "Reading discrete inputs 0-7..."
    set inputs [modbus::readDiscreteInputs $client 0 8]
    puts "Inputs: $inputs"
    puts ""

    # Write single register
    puts "Writing value 5000 to register 0..."
    modbus::writeSingleRegister $client 0 5000
    puts "Write successful"

    # Verify
    set value [modbus::client::readHoldingRegister $client 0]
    puts "Register 0 now: $value"
    puts ""

    # Write coil
    puts "Toggling coil 0..."
    set currentCoil [modbus::client::readCoil $client 0]
    puts "Current state: $currentCoil"
    modbus::writeSingleCoil $client 0 [expr {!$currentCoil}]
    set newCoil [modbus::client::readCoil $client 0]
    puts "New state: $newCoil"
    puts ""

    # Multiple unit IDs example
    puts "Reading from multiple units (if available)..."
    for {set id 1} {$id <= 3} {incr id} {
        if {[catch {
            set reg [modbus::client::readHoldingRegister $client 0 $id]
            puts "  Unit $id, Register 0: $reg"
        } err]} {
            puts "  Unit $id: No response"
        }
    }

} on error {err} {
    puts "Error: $err"
} finally {
    puts "\nClosing serial port..."
    modbus::disconnect $client
    puts "Done."
}
