# modbus.tcl - Main package file for Modbus Tcl library
#
# Modbus protocol implementation for Tcl
# Supports Modbus TCP, RTU, and ASCII
#
# Copyright (c) 2024
# License: MIT
#
# Usage:
#   package require modbus
#
#   # TCP Client
#   set client [modbus::client::create tcp "192.168.1.100" 502]
#   set regs [modbus::client::readHoldingRegisters $client 0 10]
#   modbus::client::destroy $client
#
#   # RTU Client
#   set client [modbus::client::create rtu "/dev/ttyUSB0" -baudrate 9600]
#   modbus::client::setUnitId $client 1
#   set coils [modbus::client::readCoils $client 0 16]
#   modbus::client::destroy $client

package require Tcl 8.5

namespace eval ::modbus {
    variable version 1.0.0
    variable library [file dirname [info script]]
}

# Load component files
source [file join $::modbus::library crc.tcl]
source [file join $::modbus::library protocol.tcl]
source [file join $::modbus::library rtu.tcl]
source [file join $::modbus::library tcp.tcl]
source [file join $::modbus::library client.tcl]
source [file join $::modbus::library server.tcl]

# =========================================================================
# Convenience procedures at package level
# =========================================================================

namespace eval ::modbus {

    # Quick TCP connection
    # Returns client handle
    proc connectTcp {host {port 502} args} {
        return [::modbus::client::create tcp $host $port {*}$args]
    }

    # Quick RTU connection
    # Returns client handle
    proc connectRtu {port args} {
        return [::modbus::client::create rtu $port {*}$args]
    }

    # Quick ASCII connection
    # Returns client handle
    proc connectAscii {port args} {
        return [::modbus::client::create ascii $port {*}$args]
    }

    # Close any connection
    proc disconnect {handle} {
        ::modbus::client::destroy $handle
    }

    # Export commonly used client functions to modbus namespace
    namespace export connectTcp connectRtu connectAscii disconnect

    # Create aliases for common operations
    interp alias {} ::modbus::readCoils {} ::modbus::client::readCoils
    interp alias {} ::modbus::readDiscreteInputs {} ::modbus::client::readDiscreteInputs
    interp alias {} ::modbus::readHoldingRegisters {} ::modbus::client::readHoldingRegisters
    interp alias {} ::modbus::readInputRegisters {} ::modbus::client::readInputRegisters
    interp alias {} ::modbus::writeSingleCoil {} ::modbus::client::writeSingleCoil
    interp alias {} ::modbus::writeSingleRegister {} ::modbus::client::writeSingleRegister
    interp alias {} ::modbus::writeMultipleCoils {} ::modbus::client::writeMultipleCoils
    interp alias {} ::modbus::writeMultipleRegisters {} ::modbus::client::writeMultipleRegisters
    interp alias {} ::modbus::setUnitId {} ::modbus::client::setUnitId

    # Version info
    proc version {} {
        variable version
        return $version
    }

    # Package info
    proc info {} {
        variable version
        return [dict create \
            name "modbus" \
            version $version \
            description "Modbus protocol library for Tcl" \
            transports {tcp rtu ascii} \
            functions {
                readCoils readDiscreteInputs readHoldingRegisters readInputRegisters
                writeSingleCoil writeSingleRegister writeMultipleCoils writeMultipleRegisters
                maskWriteRegister readWriteMultipleRegisters
            }]
    }
}

# Provide the package
package provide modbus $::modbus::version
