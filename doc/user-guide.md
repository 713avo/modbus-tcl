# Modbus Tcl Library - User Guide

## Introduction

The Modbus Tcl library provides a complete implementation of the Modbus protocol for Tcl applications. It supports:

- **Modbus TCP** - Communication over TCP/IP networks
- **Modbus RTU** - Binary serial communication
- **Modbus ASCII** - ASCII serial communication

Both client (master) and server (slave) modes are supported.

## Installation

### From Source

1. Copy the `lib/modbus` directory to your Tcl library path:

```bash
cp -r lib/modbus /usr/local/lib/tcl8.6/
```

Or add the library path at runtime:

```tcl
lappend auto_path /path/to/modbus-tcl/lib
package require modbus
```

### Requirements

- Tcl 8.5 or later
- For serial (RTU/ASCII): Operating system serial port support

## Quick Start

### TCP Client

```tcl
package require modbus

# Connect to server
set client [modbus::connectTcp "192.168.1.100" 502]

# Read 10 holding registers starting at address 0
set registers [modbus::readHoldingRegisters $client 0 10]
puts "Registers: $registers"

# Write a single register
modbus::writeSingleRegister $client 0 1234

# Disconnect
modbus::disconnect $client
```

### RTU Client (Serial)

```tcl
package require modbus

# Connect to serial port
set client [modbus::connectRtu "/dev/ttyUSB0" -baudrate 9600]

# Set slave ID
modbus::setUnitId $client 1

# Read coils
set coils [modbus::readCoils $client 0 16]
puts "Coils: $coils"

# Write multiple registers
modbus::writeMultipleRegisters $client 100 {1000 2000 3000}

# Disconnect
modbus::disconnect $client
```

## Understanding Modbus

### Data Types

Modbus defines four primary data types:

| Type | Access | Size | Address Range |
|------|--------|------|---------------|
| Coils | Read/Write | 1 bit | 00001-09999 |
| Discrete Inputs | Read Only | 1 bit | 10001-19999 |
| Input Registers | Read Only | 16 bits | 30001-39999 |
| Holding Registers | Read/Write | 16 bits | 40001-49999 |

**Note:** This library uses 0-based addressing. Traditional Modbus documentation uses 1-based addressing.

### Function Codes

Common function codes implemented:

| Code | Function | Description |
|------|----------|-------------|
| 0x01 | Read Coils | Read 1-2000 coils |
| 0x02 | Read Discrete Inputs | Read 1-2000 inputs |
| 0x03 | Read Holding Registers | Read 1-125 registers |
| 0x04 | Read Input Registers | Read 1-125 registers |
| 0x05 | Write Single Coil | Write one coil |
| 0x06 | Write Single Register | Write one register |
| 0x0F | Write Multiple Coils | Write 1-1968 coils |
| 0x10 | Write Multiple Registers | Write 1-123 registers |
| 0x16 | Mask Write Register | Bit manipulation |
| 0x17 | Read/Write Registers | Combined operation |

## Transport Modes

### Modbus TCP

Modbus TCP encapsulates Modbus protocol in TCP/IP packets. Default port is 502.

```tcl
set client [modbus::connectTcp "192.168.1.100" 502 \
    -timeout 5000 \
    -retries 3 \
    -keepalive 1]
```

**Unit ID:** For TCP, unit ID is typically 0 or 255 (ignored by most devices). Use non-zero unit IDs when communicating through Modbus gateways.

### Modbus RTU

Modbus RTU uses binary framing with CRC-16 error checking over serial lines.

```tcl
set client [modbus::connectRtu "/dev/ttyUSB0" \
    -baudrate 9600 \
    -databits 8 \
    -parity none \
    -stopbits 1 \
    -timeout 1000]
```

**Common Configurations:**
- 9600-8-N-1 (default)
- 19200-8-E-1
- 38400-8-N-1

### Modbus ASCII

Modbus ASCII uses ASCII hex encoding with LRC error checking. Less common but more human-readable.

```tcl
set client [modbus::connectAscii "/dev/ttyUSB0" \
    -baudrate 9600 \
    -databits 7 \
    -parity even \
    -stopbits 1]
```

## Working with Data

### Reading Single Values

```tcl
# Single coil
set status [modbus::client::readCoil $client 0]

# Single register
set value [modbus::client::readHoldingRegister $client 100]
```

### Reading Multiple Values

```tcl
# Read 16 coils
set coils [modbus::readCoils $client 0 16]
foreach coil $coils {
    puts "Coil: $coil"
}

# Read 10 registers
set regs [modbus::readHoldingRegisters $client 0 10]
foreach reg $regs {
    puts "Register: $reg"
}
```

### Writing Values

```tcl
# Single coil ON/OFF
modbus::writeSingleCoil $client 0 1   ;# ON
modbus::writeSingleCoil $client 0 0   ;# OFF

# Single register
modbus::writeSingleRegister $client 100 12345

# Multiple coils
modbus::writeMultipleCoils $client 0 {1 0 1 1 0 0 0 1}

# Multiple registers
modbus::writeMultipleRegisters $client 100 {100 200 300 400 500}
```

### 32-bit Values

Many devices store 32-bit values across two consecutive 16-bit registers:

```tcl
# Read 32-bit unsigned integer
set value [modbus::client::readUint32 $client 100]

# Read 32-bit signed integer
set value [modbus::client::readInt32 $client 100]

# Read 32-bit float (IEEE 754)
set temp [modbus::client::readFloat32 $client 100]

# Write 32-bit values
modbus::client::writeUint32 $client 100 123456789
modbus::client::writeFloat32 $client 102 3.14159
```

### Strings

```tcl
# Read string (16 characters from 8 registers)
set name [modbus::client::readString $client 200 16]

# Write string (padded to 16 characters)
modbus::client::writeString $client 200 "Hello World" 16
```

### Batch Operations

Read multiple ranges efficiently:

```tcl
set data [modbus::client::batchRead $client {
    {holding 0 10 "config"}
    {holding 100 20 "process"}
    {input 0 8 "sensors"}
    {coils 0 32 "status"}
}]

puts "Config: [dict get $data config]"
puts "Sensors: [dict get $data sensors]"
```

## Error Handling

### Basic Error Handling

```tcl
if {[catch {
    set regs [modbus::readHoldingRegisters $client 0 10]
} err]} {
    puts "Error: $err"
}
```

### Modbus Exceptions

When the server returns an exception:

```tcl
catch {modbus::readHoldingRegisters $client 99999 10} err
# Error: Modbus exception: Illegal Data Address (code 2)
```

Exception codes:
- **1** - Illegal Function
- **2** - Illegal Data Address
- **3** - Illegal Data Value
- **4** - Server Device Failure
- **5** - Acknowledge (long operation)
- **6** - Server Device Busy

### Timeout and Retry

Configure timeouts and retries:

```tcl
# TCP
set client [modbus::connectTcp "host" 502 \
    -timeout 10000 \
    -retries 5]

# RTU
set client [modbus::connectRtu "/dev/ttyUSB0" \
    -timeout 2000 \
    -retries 3]
```

## Server (Slave) Mode

### Creating a Data Model

```tcl
set server [modbus::server::create \
    -unitId 1 \
    -holdingSize 1000 \
    -inputSize 100]
```

### Setting Values

```tcl
# Set holding registers
modbus::server::setHoldingRegister $server 0 1234
modbus::server::setHoldingRegisters $server 100 {100 200 300}

# Set input registers (simulated sensor data)
modbus::server::setInputRegister $server 0 [expr {int(rand() * 1000)}]

# Set coils
modbus::server::setCoil $server 0 1
modbus::server::setCoils $server 8 {1 0 1 1 0 0 0 1}
```

### TCP Server

```tcl
# Request handler
proc handleRequest {unitId pdu} {
    global server
    return [modbus::server::processRequest $server $unitId $pdu]
}

# Start server on port 502
set tcpServer [modbus::tcp::server::start 502 handleRequest]

# Keep running
vwait forever

# To stop:
modbus::tcp::server::stop $tcpServer
```

### Write Callbacks

Monitor when clients write to the server:

```tcl
proc onDataChanged {handle type address value} {
    puts "Write: $type at $address = $value"
}

modbus::server::onWrite $server onDataChanged
```

## Best Practices

### Connection Management

```tcl
# Always use try/finally or catch for cleanup
try {
    set client [modbus::connectTcp "192.168.1.100"]
    # ... operations ...
} finally {
    catch {modbus::disconnect $client}
}
```

### Polling

```tcl
proc pollDevice {client} {
    if {[catch {
        set regs [modbus::readHoldingRegisters $client 0 10]
        processData $regs
    } err]} {
        puts "Poll error: $err"
        # Consider reconnect logic
    }
    after 1000 [list pollDevice $client]
}

set client [modbus::connectTcp "192.168.1.100"]
after 0 [list pollDevice $client]
vwait forever
```

### Multiple Devices

```tcl
# TCP - separate connections
set device1 [modbus::connectTcp "192.168.1.100"]
set device2 [modbus::connectTcp "192.168.1.101"]

# RTU - single connection, multiple unit IDs
set serial [modbus::connectRtu "/dev/ttyUSB0"]

set pump1 [modbus::readHoldingRegisters $serial 0 10 1]  ;# Unit 1
set pump2 [modbus::readHoldingRegisters $serial 0 10 2]  ;# Unit 2
set pump3 [modbus::readHoldingRegisters $serial 0 10 3]  ;# Unit 3
```

### Performance Tips

1. **Batch reads** - Read multiple registers in one transaction
2. **Appropriate timeouts** - Don't set too long or too short
3. **Connection reuse** - Keep connections open for repeated operations
4. **Error recovery** - Implement reconnection logic

## Troubleshooting

### Connection Issues

**TCP:**
- Check IP address and port
- Verify firewall settings
- Test with `telnet host 502`

**RTU:**
- Verify serial port permissions
- Check baud rate matches device
- Ensure correct parity and stop bits
- Test with terminal program

### No Response

- Check unit/slave ID
- Verify address range
- Increase timeout
- Check physical connections

### CRC Errors (RTU)

- Verify communication parameters
- Check for electrical noise
- Reduce baud rate
- Use proper termination

### Wrong Data

- Verify byte order (big/little endian)
- Check address mapping (0-based vs 1-based)
- Verify data type interpretation

## Examples

See the `examples/` directory for complete working examples:

- `tcp_client.tcl` - Basic TCP client
- `rtu_client.tcl` - RTU serial client
- `tcp_server.tcl` - TCP server/slave
- `polling.tcl` - Continuous polling
- `data_logger.tcl` - Data logging application
