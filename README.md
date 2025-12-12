# Modbus Tcl Library

A complete, robust Modbus protocol implementation for Tcl.

## Features

- **Multiple Transports**
  - Modbus TCP (Ethernet)
  - Modbus RTU (Serial binary)
  - Modbus ASCII (Serial ASCII)

- **Client (Master) Mode**
  - All standard Modbus function codes
  - Automatic retry and timeout handling
  - 32-bit integer and float support
  - String read/write helpers
  - Batch operations

- **Server (Slave) Mode**
  - TCP server with multi-client support
  - Complete data model (coils, registers)
  - Write event callbacks

- **Robust Implementation**
  - CRC-16 validation for RTU
  - LRC validation for ASCII
  - Exception handling
  - Connection management

## Requirements

- Tcl 8.5 or later
- For serial communication: OS serial port support

## Installation

### Option 1: Copy to Tcl Library Path

```bash
cp -r lib/modbus /usr/local/lib/tcl8.6/
```

### Option 2: Add to auto_path at Runtime

```tcl
lappend auto_path /path/to/modbus-tcl/lib
package require modbus
```

## Quick Start

### TCP Client

```tcl
package require modbus

# Connect to Modbus TCP server
set client [modbus::connectTcp "192.168.1.100" 502]

# Read 10 holding registers starting at address 0
set registers [modbus::readHoldingRegisters $client 0 10]
puts "Registers: $registers"

# Write a value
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

# Disconnect
modbus::disconnect $client
```

### TCP Server

```tcl
package require modbus

# Create data model
set dataModel [modbus::server::create -unitId 1]

# Set initial values
modbus::server::setHoldingRegisters $dataModel 0 {100 200 300 400 500}

# Request handler
proc handleRequest {unitId pdu} {
    global dataModel
    return [modbus::server::processRequest $dataModel $unitId $pdu]
}

# Start server on port 502
set server [modbus::tcp::server::start 502 handleRequest]

# Run event loop
vwait forever
```

## Supported Function Codes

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
| 0x17 | Read/Write Multiple Registers | Atomic read and write |

## API Reference

### Connection Functions

```tcl
# TCP connection
modbus::connectTcp host ?port? ?options?
  -timeout ms     # Connection timeout (default: 5000)
  -retries n      # Retry count (default: 3)
  -keepalive bool # TCP keepalive (default: 1)

# RTU connection
modbus::connectRtu port ?options?
  -baudrate n     # Baud rate (default: 9600)
  -databits n     # Data bits (default: 8)
  -parity str     # none, odd, even (default: none)
  -stopbits n     # Stop bits (default: 1)
  -timeout ms     # Response timeout (default: 1000)
  -retries n      # Retry count (default: 3)

# Disconnect
modbus::disconnect handle
```

### Read Functions

```tcl
modbus::readCoils handle startAddress quantity ?unitId?
modbus::readDiscreteInputs handle startAddress quantity ?unitId?
modbus::readHoldingRegisters handle startAddress quantity ?unitId?
modbus::readInputRegisters handle startAddress quantity ?unitId?
```

### Write Functions

```tcl
modbus::writeSingleCoil handle address value ?unitId?
modbus::writeSingleRegister handle address value ?unitId?
modbus::writeMultipleCoils handle startAddress values ?unitId?
modbus::writeMultipleRegisters handle startAddress values ?unitId?
```

### Convenience Functions

```tcl
# Single value reads
modbus::client::readCoil handle address
modbus::client::readHoldingRegister handle address

# 32-bit values
modbus::client::readUint32 handle address
modbus::client::readInt32 handle address
modbus::client::readFloat32 handle address
modbus::client::writeUint32 handle address value
modbus::client::writeFloat32 handle address value

# Strings
modbus::client::readString handle address length
modbus::client::writeString handle address string maxLength

# Batch operations
modbus::client::batchRead handle ranges
```

## Examples

The `examples/` directory contains working examples:

- **tcp_client.tcl** - Basic TCP client operations
- **rtu_client.tcl** - RTU serial client
- **tcp_server.tcl** - TCP server with data simulation
- **polling.tcl** - Continuous polling with reconnection
- **data_logger.tcl** - Log data to CSV file
- **batch_operations.tcl** - Advanced data operations

### Running Examples

```bash
# Start the test server
tclsh examples/tcp_server.tcl 5020

# In another terminal, run the client
tclsh examples/tcp_client.tcl localhost 5020
```

## Error Handling

All functions throw Tcl errors on failure:

```tcl
if {[catch {
    set regs [modbus::readHoldingRegisters $client 0 10]
} err]} {
    puts "Error: $err"
}
```

Modbus exceptions include the exception name and code:

```
Error: Modbus exception: Illegal Data Address (code 2)
```

## Project Structure

```
modbus-tcl/
├── README.md
├── lib/
│   └── modbus/
│       ├── pkgIndex.tcl    # Package index
│       ├── modbus.tcl      # Main package file
│       ├── crc.tcl         # CRC-16 calculation
│       ├── protocol.tcl    # Protocol definitions
│       ├── tcp.tcl         # TCP transport
│       ├── rtu.tcl         # RTU/ASCII transport
│       ├── client.tcl      # High-level client API
│       └── server.tcl      # Server data model
├── doc/
│   ├── api-reference.md    # Complete API reference
│   └── user-guide.md       # User guide
└── examples/
    ├── tcp_client.tcl
    ├── rtu_client.tcl
    ├── tcp_server.tcl
    ├── polling.tcl
    ├── data_logger.tcl
    └── batch_operations.tcl
```

## Documentation

- [API Reference](doc/api-reference.md) - Complete API documentation
- [User Guide](doc/user-guide.md) - Detailed usage guide

## License

MIT License

## Contributing

Contributions are welcome! Please feel free to submit issues and pull requests.

## References

- [Modbus Protocol Specification](https://modbus.org/specs.php)
- [Modbus TCP/IP Implementation Guide](https://modbus.org/docs/Modbus_Messaging_Implementation_Guide_V1_0b.pdf)
