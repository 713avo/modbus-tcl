#!/usr/bin/env tclsh
#
# tcp_server.tcl - Modbus TCP Server Example
#
# This example creates a Modbus TCP server (slave) that responds to client requests.
# Usage: tclsh tcp_server.tcl ?port?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Configuration
set port [lindex $argv 0]
if {$port eq ""} {
    set port 5020  ;# Use non-privileged port for testing
}

puts "Modbus TCP Server Example"
puts "========================="
puts "Starting server on port $port..."

# Create server data model
set dataModel [modbus::server::create \
    -unitId 1 \
    -coilsSize 1000 \
    -discreteSize 1000 \
    -holdingSize 1000 \
    -inputSize 1000]

# Initialize some data
puts "Initializing data model..."

# Set some holding registers
modbus::server::setHoldingRegisters $dataModel 0 {
    1000 2000 3000 4000 5000
    6000 7000 8000 9000 10000
}

# Set some coils
modbus::server::setCoils $dataModel 0 {1 0 1 1 0 0 0 1}

# Set some input registers (simulating sensor values)
modbus::server::setInputRegisters $dataModel 0 {
    250   ;# Temperature (25.0 C)
    650   ;# Humidity (65.0%)
    1013  ;# Pressure (1013 hPa)
    120   ;# Voltage (12.0 V)
}

# Set discrete inputs
modbus::server::setDiscreteInput $dataModel 0 1  ;# Sensor 1 OK
modbus::server::setDiscreteInput $dataModel 1 1  ;# Sensor 2 OK
modbus::server::setDiscreteInput $dataModel 2 0  ;# Sensor 3 FAULT
modbus::server::setDiscreteInput $dataModel 3 1  ;# Sensor 4 OK

# Callback for write events
proc onWriteEvent {handle type address value} {
    puts "WRITE EVENT: $type at address $address"
    switch $type {
        coil {
            puts "  Coil $address set to: $value"
        }
        register {
            puts "  Register $address set to: $value"
        }
        coils {
            puts "  $value coils written starting at $address"
        }
        registers {
            puts "  $value registers written starting at $address"
        }
    }
}

modbus::server::onWrite $dataModel onWriteEvent

# Request handler
proc handleRequest {unitId pdu} {
    global dataModel

    binary scan $pdu c fc
    set fc [expr {$fc & 0xFF}]
    set fcName [::modbus::protocol::getFunctionName $fc]

    puts "REQUEST: Unit=$unitId, FC=$fc ($fcName)"

    set response [modbus::server::processRequest $dataModel $unitId $pdu]

    # Check if response is exception
    binary scan $response c respFc
    if {[::modbus::protocol::isException $respFc]} {
        set ex [::modbus::protocol::parseException $response]
        puts "  EXCEPTION: [dict get $ex message]"
    } else {
        puts "  Response sent"
    }

    return $response
}

# Start TCP server
set tcpServer [modbus::tcp::server::start $port handleRequest]

puts "Server started!"
puts ""
puts "Server is listening on port $port"
puts "Unit ID: 1"
puts ""
puts "Available data:"
puts "  Holding Registers 0-9: Initial values 1000-10000"
puts "  Input Registers 0-3: Simulated sensors"
puts "  Coils 0-7: Initial pattern"
puts "  Discrete Inputs 0-3: Sensor status"
puts ""
puts "Press Ctrl+C to stop the server"
puts ""

# Simulate changing input values every second
proc updateInputs {} {
    global dataModel

    # Simulate temperature variation
    set temp [expr {245 + int(rand() * 10)}]
    modbus::server::setInputRegister $dataModel 0 $temp

    # Simulate humidity
    set humid [expr {640 + int(rand() * 20)}]
    modbus::server::setInputRegister $dataModel 1 $humid

    after 1000 updateInputs
}

after 1000 updateInputs

# Run event loop
vwait forever
