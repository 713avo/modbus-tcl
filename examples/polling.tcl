#!/usr/bin/env tclsh
#
# polling.tcl - Continuous Modbus Polling Example
#
# This example demonstrates how to continuously poll a Modbus device
# with proper error handling and reconnection logic.
# Usage: tclsh polling.tcl ?host? ?port?

# Add library path
lappend auto_path [file join [file dirname [info script]] .. lib]
package require modbus

# Configuration
set host [lindex $argv 0]
set port [lindex $argv 1]
set pollInterval 1000  ;# milliseconds

if {$host eq ""} {
    set host "localhost"
}
if {$port eq ""} {
    set port 5020
}

# Global state
set client ""
set connected 0
set pollCount 0
set errorCount 0

puts "Modbus Continuous Polling Example"
puts "================================="
puts "Target: $host:$port"
puts "Poll Interval: ${pollInterval}ms"
puts ""
puts "Press Ctrl+C to stop"
puts ""

# Connect to device
proc connect {} {
    global client connected host port

    puts "Connecting to $host:$port..."

    if {[catch {
        set client [modbus::connectTcp $host $port -timeout 5000 -retries 2]
        set connected 1
        puts "Connected!"
        return 1
    } err]} {
        puts "Connection failed: $err"
        set connected 0
        return 0
    }
}

# Disconnect from device
proc disconnect {} {
    global client connected

    if {$connected && $client ne ""} {
        catch {modbus::disconnect $client}
        set connected 0
        set client ""
    }
}

# Reconnect with backoff
proc reconnect {} {
    global connected

    disconnect

    # Try to reconnect with increasing delay
    set delays {1000 2000 5000 10000 30000}
    set attempt 0

    while {!$connected} {
        set delay [lindex $delays [expr {min($attempt, [llength $delays]-1)}]]
        puts "Reconnecting in [expr {$delay/1000}] seconds..."
        after $delay

        if {[connect]} {
            return 1
        }
        incr attempt
    }
}

# Poll device
proc poll {} {
    global client connected pollInterval pollCount errorCount

    if {!$connected} {
        reconnect
        if {!$connected} {
            after $pollInterval poll
            return
        }
    }

    incr pollCount

    # Read data
    if {[catch {
        # Read holding registers
        set holdingRegs [modbus::readHoldingRegisters $client 0 10]

        # Read input registers
        set inputRegs [modbus::readInputRegisters $client 0 4]

        # Read coils
        set coils [modbus::readCoils $client 0 8]

        # Display data
        puts "\n=== Poll #$pollCount ==="
        puts "Timestamp: [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}]"
        puts ""
        puts "Holding Registers (0-9):"
        puts "  $holdingRegs"
        puts ""
        puts "Input Registers (0-3):"
        puts "  \[0\] Temperature: [format %.1f [expr {[lindex $inputRegs 0] / 10.0}]] C"
        puts "  \[1\] Humidity:    [format %.1f [expr {[lindex $inputRegs 1] / 10.0}]] %"
        puts "  \[2\] Pressure:    [lindex $inputRegs 2] hPa"
        puts "  \[3\] Voltage:     [format %.1f [expr {[lindex $inputRegs 3] / 10.0}]] V"
        puts ""
        puts "Coils (0-7): $coils"
        puts ""
        puts "Statistics: Polls=$pollCount, Errors=$errorCount"

    } err]} {
        incr errorCount
        puts "Poll error: $err"

        # Check if we need to reconnect
        if {![modbus::tcp::isConnected $client]} {
            set connected 0
            puts "Connection lost. Will reconnect..."
        }
    }

    # Schedule next poll
    after $pollInterval poll
}

# Cleanup on exit
proc cleanup {} {
    global client connected
    puts "\nShutting down..."
    disconnect
    puts "Goodbye!"
    exit 0
}

# Handle Ctrl+C
signal trap SIGINT cleanup

# Initial connection
if {![connect]} {
    puts "Initial connection failed. Starting reconnection loop..."
}

# Start polling
after 0 poll

# Run event loop
vwait forever
