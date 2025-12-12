# pkgIndex.tcl - Package index for modbus
#
# This file is sourced by Tcl's package mechanism when searching for packages.
# It tells Tcl how to load the modbus package.

if {![package vsatisfies [package provide Tcl] 8.5]} {
    return
}

package ifneeded modbus 1.0.0 [list source [file join $dir modbus.tcl]]
