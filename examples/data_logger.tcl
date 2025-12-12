#!/usr/bin/env tclsh
#
# data_logger.tcl - Modbus Data Logger Example
#
# This example logs Modbus data to a CSV file at regular intervals.
# Usage: tclsh data_logger.tcl ?config_file?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Default configuration
set config {
    transport   tcp
    host        localhost
    port        5020
    serial_port /dev/ttyUSB0
    baudrate    9600
    unit_id     1
    interval    5000
    output_file modbus_log.csv
    registers   {
        {holding 0 temperature "Temperature"}
        {holding 1 humidity "Humidity"}
        {holding 2 pressure "Pressure"}
        {input 0 sensor1 "Sensor 1"}
        {input 1 sensor2 "Sensor 2"}
    }
}

# Parse command line config file
set configFile [lindex $argv 0]
if {$configFile ne "" && [file exists $configFile]} {
    puts "Loading configuration from $configFile"
    set f [open $configFile r]
    set config [read $f]
    close $f
}

# Extract config values
set transport   [dict get $config transport]
set host        [dict get $config host]
set port        [dict get $config port]
set serialPort  [dict get $config serial_port]
set baudrate    [dict get $config baudrate]
set unitId      [dict get $config unit_id]
set interval    [dict get $config interval]
set outputFile  [dict get $config output_file]
set registers   [dict get $config registers]

# Global state
set client ""
set logFile ""
set sampleCount 0

puts "Modbus Data Logger"
puts "=================="
puts "Transport: $transport"
if {$transport eq "tcp"} {
    puts "Host: $host:$port"
} else {
    puts "Serial: $serialPort @ $baudrate"
}
puts "Unit ID: $unitId"
puts "Interval: ${interval}ms"
puts "Output: $outputFile"
puts ""

# Connect to device
proc connect {} {
    global client transport host port serialPort baudrate unitId

    puts "Connecting..."

    if {[catch {
        if {$transport eq "tcp"} {
            set client [modbus::connectTcp $host $port -timeout 5000]
        } else {
            set client [modbus::connectRtu $serialPort -baudrate $baudrate]
        }
        modbus::setUnitId $client $unitId
        puts "Connected!"
        return 1
    } err]} {
        puts "Connection failed: $err"
        return 0
    }
}

# Initialize log file
proc initLogFile {} {
    global logFile outputFile registers

    set logFile [open $outputFile w]

    # Write header
    set header [list "Timestamp" "Unix_Time"]
    foreach reg $registers {
        lappend header [lindex $reg 3]
    }
    puts $logFile [join $header ","]
    flush $logFile

    puts "Log file initialized: $outputFile"
}

# Read a single register value
proc readValue {type address} {
    global client

    switch $type {
        holding {
            return [modbus::client::readHoldingRegister $client $address]
        }
        input {
            return [modbus::client::readInputRegister $client $address]
        }
        coil {
            return [modbus::client::readCoil $client $address]
        }
        discrete {
            return [modbus::client::readDiscreteInput $client $address]
        }
    }
    return ""
}

# Log data sample
proc logSample {} {
    global client logFile registers sampleCount interval

    incr sampleCount

    set timestamp [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}]
    set unixTime [clock seconds]

    # Read all values
    set values [list]
    set errors 0

    foreach reg $registers {
        set type [lindex $reg 0]
        set addr [lindex $reg 1]
        set name [lindex $reg 2]

        if {[catch {
            set value [readValue $type $addr]
            lappend values $value
        } err]} {
            lappend values "ERR"
            incr errors
        }
    }

    # Write to CSV
    set row [list $timestamp $unixTime {*}$values]
    puts $logFile [join $row ","]
    flush $logFile

    # Console output
    puts "\[$sampleCount\] $timestamp"
    set idx 0
    foreach reg $registers {
        set label [lindex $reg 3]
        set value [lindex $values $idx]
        puts "  $label: $value"
        incr idx
    }

    if {$errors > 0} {
        puts "  (${errors} read errors)"
    }
    puts ""

    # Schedule next sample
    after $interval logSample
}

# Cleanup
proc cleanup {} {
    global client logFile sampleCount

    puts "\nShutting down..."
    puts "Total samples logged: $sampleCount"

    catch {close $logFile}
    catch {modbus::disconnect $client}

    puts "Done."
    exit 0
}

# Signal handler
proc handleSignal {} {
    cleanup
}

# Try to set up signal handling
catch {signal trap SIGINT handleSignal}

# Main
if {![connect]} {
    puts "Failed to connect. Exiting."
    exit 1
}

initLogFile

puts ""
puts "Logging started. Press Ctrl+C to stop."
puts ""

# Start logging
after 0 logSample

# Event loop
vwait forever
