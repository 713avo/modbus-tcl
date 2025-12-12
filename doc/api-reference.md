# Modbus Tcl Library - API Reference

## Table of Contents

- [Package Loading](#package-loading)
- [Quick Start Functions](#quick-start-functions)
- [Client API](#client-api)
- [TCP Transport](#tcp-transport)
- [RTU Transport](#rtu-transport)
- [Server API](#server-api)
- [Protocol Functions](#protocol-functions)

---

## Package Loading

```tcl
package require modbus
```

The package auto-loads all required components.

---

## Quick Start Functions

### modbus::connectTcp

Connect to a Modbus TCP server.

```tcl
modbus::connectTcp host ?port? ?options...?
```

**Parameters:**
- `host` - Server hostname or IP address
- `port` - TCP port (default: 502)
- `-timeout ms` - Connection timeout in milliseconds (default: 5000)
- `-retries n` - Number of retry attempts (default: 3)
- `-keepalive bool` - Enable TCP keepalive (default: 1)

**Returns:** Client handle

**Example:**
```tcl
set client [modbus::connectTcp "192.168.1.100"]
set client [modbus::connectTcp "192.168.1.100" 5020 -timeout 10000]
```

### modbus::connectRtu

Connect via Modbus RTU (serial).

```tcl
modbus::connectRtu port ?options...?
```

**Parameters:**
- `port` - Serial port (e.g., /dev/ttyUSB0, COM1)
- `-baudrate n` - Baud rate (default: 9600)
- `-databits n` - Data bits (default: 8)
- `-parity str` - Parity: none, odd, even (default: none)
- `-stopbits n` - Stop bits (default: 1)
- `-timeout ms` - Response timeout (default: 1000)
- `-retries n` - Number of retries (default: 3)

**Returns:** Client handle

**Example:**
```tcl
set client [modbus::connectRtu "/dev/ttyUSB0" -baudrate 19200]
```

### modbus::connectAscii

Connect via Modbus ASCII (serial).

```tcl
modbus::connectAscii port ?options...?
```

**Parameters:** Same as `connectRtu`, but defaults to 7 data bits and even parity.

**Returns:** Client handle

### modbus::disconnect

Close a Modbus connection.

```tcl
modbus::disconnect handle
```

---

## Client API

All client functions are in the `::modbus::client` namespace. Aliases exist in `::modbus` namespace.

### modbus::client::create

Create a new Modbus client with specified transport.

```tcl
modbus::client::create transport args...
```

**Parameters:**
- `transport` - Transport type: "tcp", "rtu", or "ascii"
- `args` - Transport-specific arguments

**Returns:** Client handle

### modbus::client::destroy

Destroy a client and close its connection.

```tcl
modbus::client::destroy handle
```

### modbus::client::setUnitId

Set the default unit/slave ID for the client.

```tcl
modbus::client::setUnitId handle unitId
```

### modbus::client::getUnitId

Get the current default unit ID.

```tcl
modbus::client::getUnitId handle
```

---

## Modbus Functions

### Read Functions

#### readCoils (FC 0x01)

Read coil status (discrete outputs).

```tcl
modbus::client::readCoils handle startAddress quantity ?unitId?
```

**Parameters:**
- `startAddress` - Starting address (0-65535)
- `quantity` - Number of coils (1-2000)
- `unitId` - Optional unit ID override

**Returns:** List of boolean values (0 or 1)

**Example:**
```tcl
set coils [modbus::readCoils $client 0 16]
# Returns: {1 0 1 1 0 0 0 1 1 1 0 0 1 0 1 0}
```

#### readDiscreteInputs (FC 0x02)

Read discrete input status.

```tcl
modbus::client::readDiscreteInputs handle startAddress quantity ?unitId?
```

**Parameters:** Same as `readCoils`

**Returns:** List of boolean values

#### readHoldingRegisters (FC 0x03)

Read holding register contents.

```tcl
modbus::client::readHoldingRegisters handle startAddress quantity ?unitId?
```

**Parameters:**
- `startAddress` - Starting address (0-65535)
- `quantity` - Number of registers (1-125)
- `unitId` - Optional unit ID override

**Returns:** List of 16-bit unsigned values

**Example:**
```tcl
set regs [modbus::readHoldingRegisters $client 100 10]
# Returns: {1234 5678 0 100 255 ...}
```

#### readInputRegisters (FC 0x04)

Read input register contents.

```tcl
modbus::client::readInputRegisters handle startAddress quantity ?unitId?
```

**Parameters:** Same as `readHoldingRegisters`

**Returns:** List of 16-bit unsigned values

### Write Functions

#### writeSingleCoil (FC 0x05)

Write a single coil.

```tcl
modbus::client::writeSingleCoil handle address value ?unitId?
```

**Parameters:**
- `address` - Coil address (0-65535)
- `value` - Boolean value (0/1, true/false)

**Returns:** Dict with `address` and `value`

**Example:**
```tcl
modbus::writeSingleCoil $client 0 1    ;# Turn ON
modbus::writeSingleCoil $client 0 0    ;# Turn OFF
```

#### writeSingleRegister (FC 0x06)

Write a single holding register.

```tcl
modbus::client::writeSingleRegister handle address value ?unitId?
```

**Parameters:**
- `address` - Register address (0-65535)
- `value` - 16-bit value (0-65535)

**Returns:** Dict with `address` and `value`

#### writeMultipleCoils (FC 0x0F)

Write multiple coils.

```tcl
modbus::client::writeMultipleCoils handle startAddress values ?unitId?
```

**Parameters:**
- `startAddress` - Starting address
- `values` - List of boolean values (1-1968 values)

**Returns:** Dict with `address` and `quantity`

**Example:**
```tcl
modbus::writeMultipleCoils $client 0 {1 0 1 1 0 0 0 1}
```

#### writeMultipleRegisters (FC 0x10)

Write multiple holding registers.

```tcl
modbus::client::writeMultipleRegisters handle startAddress values ?unitId?
```

**Parameters:**
- `startAddress` - Starting address
- `values` - List of 16-bit values (1-123 values)

**Returns:** Dict with `address` and `quantity`

**Example:**
```tcl
modbus::writeMultipleRegisters $client 100 {1000 2000 3000}
```

### Advanced Functions

#### maskWriteRegister (FC 0x16)

Modify a register using AND/OR masks.

```tcl
modbus::client::maskWriteRegister handle address andMask orMask ?unitId?
```

Formula: `Result = (Current AND andMask) OR (orMask AND NOT andMask)`

**Example:**
```tcl
# Set bit 3, clear bit 7
modbus::maskWriteRegister $client 100 0xFF7F 0x0008
```

#### readWriteMultipleRegisters (FC 0x17)

Read and write registers in a single transaction.

```tcl
modbus::client::readWriteMultipleRegisters handle readAddr readQty writeAddr writeValues ?unitId?
```

**Returns:** List of read register values

---

## Convenience Functions

### Single Value Functions

```tcl
modbus::client::readCoil handle address ?unitId?
modbus::client::readDiscreteInput handle address ?unitId?
modbus::client::readHoldingRegister handle address ?unitId?
modbus::client::readInputRegister handle address ?unitId?
```

### 32-bit Value Functions

```tcl
modbus::client::readUint32 handle address ?unitId?
modbus::client::readInt32 handle address ?unitId?
modbus::client::readFloat32 handle address ?unitId?
modbus::client::writeUint32 handle address value ?unitId?
modbus::client::writeFloat32 handle address value ?unitId?
```

### String Functions

```tcl
modbus::client::readString handle address length ?unitId?
modbus::client::writeString handle address string maxLength ?unitId?
```

### Batch Read

Read multiple ranges in sequence.

```tcl
modbus::client::batchRead handle ranges ?unitId?
```

**Example:**
```tcl
set data [modbus::client::batchRead $client {
    {holding 0 10 "config"}
    {holding 100 5 "status"}
    {input 0 20 "sensors"}
}]

puts [dict get $data config]
puts [dict get $data status]
```

---

## TCP Transport API

### modbus::tcp::connect

```tcl
modbus::tcp::connect host ?port? ?options...?
```

### modbus::tcp::disconnect

```tcl
modbus::tcp::disconnect handle
```

### modbus::tcp::transaction

Low-level transaction.

```tcl
modbus::tcp::transaction handle unitId pdu
```

### modbus::tcp::isConnected

```tcl
modbus::tcp::isConnected handle
```

### modbus::tcp::reconnect

```tcl
modbus::tcp::reconnect handle
```

---

## RTU Transport API

### modbus::rtu::open

```tcl
modbus::rtu::open port ?options...?
```

### modbus::rtu::close

```tcl
modbus::rtu::close handle
```

### modbus::rtu::transaction

```tcl
modbus::rtu::transaction handle unitId pdu
```

### modbus::rtu::broadcast

Send broadcast message (no response).

```tcl
modbus::rtu::broadcast handle pdu
```

---

## Server API

### modbus::server::create

Create a server data model.

```tcl
modbus::server::create ?options...?
```

**Options:**
- `-unitId n` - Unit ID (default: 1)
- `-coilsSize n` - Number of coils (default: 65536)
- `-discreteSize n` - Number of discrete inputs (default: 65536)
- `-holdingSize n` - Number of holding registers (default: 65536)
- `-inputSize n` - Number of input registers (default: 65536)

### Data Access Functions

```tcl
modbus::server::setCoil handle address value
modbus::server::getCoil handle address
modbus::server::setCoils handle startAddress values

modbus::server::setDiscreteInput handle address value
modbus::server::getDiscreteInput handle address

modbus::server::setHoldingRegister handle address value
modbus::server::getHoldingRegister handle address
modbus::server::setHoldingRegisters handle startAddress values
modbus::server::getHoldingRegisters handle startAddress quantity

modbus::server::setInputRegister handle address value
modbus::server::getInputRegister handle address
modbus::server::setInputRegisters handle startAddress values
```

### modbus::server::onWrite

Register callback for write events.

```tcl
modbus::server::onWrite handle callback
```

Callback signature: `proc callback {handle type address value}`

### modbus::server::processRequest

Process incoming PDU (used by transport layers).

```tcl
modbus::server::processRequest handle unitId pdu
```

---

## TCP Server

### modbus::tcp::server::start

Start TCP server.

```tcl
modbus::tcp::server::start port callback ?options...?
```

**Parameters:**
- `port` - TCP port to listen on
- `callback` - Request handler: `proc callback {unitId pdu}`

**Options:**
- `-maxclients n` - Maximum concurrent clients (default: 10)

### modbus::tcp::server::stop

```tcl
modbus::tcp::server::stop handle
```

### modbus::tcp::server::clients

List connected clients.

```tcl
modbus::tcp::server::clients handle
```

---

## Error Handling

All functions throw Tcl errors on failure. Modbus exceptions are reported with the exception name and code:

```tcl
if {[catch {modbus::readHoldingRegisters $client 0 10} err]} {
    puts "Error: $err"
    # Error: Modbus exception: Illegal Data Address (code 2)
}
```

---

## Protocol Constants

Available in `::modbus::protocol` namespace:

### Function Codes
- `FC_READ_COILS` (0x01)
- `FC_READ_DISCRETE_INPUTS` (0x02)
- `FC_READ_HOLDING_REGISTERS` (0x03)
- `FC_READ_INPUT_REGISTERS` (0x04)
- `FC_WRITE_SINGLE_COIL` (0x05)
- `FC_WRITE_SINGLE_REGISTER` (0x06)
- `FC_WRITE_MULTIPLE_COILS` (0x0F)
- `FC_WRITE_MULTIPLE_REGISTERS` (0x10)
- `FC_MASK_WRITE_REGISTER` (0x16)
- `FC_READ_WRITE_MULTIPLE_REGISTERS` (0x17)

### Exception Codes
- `EX_ILLEGAL_FUNCTION` (0x01)
- `EX_ILLEGAL_DATA_ADDRESS` (0x02)
- `EX_ILLEGAL_DATA_VALUE` (0x03)
- `EX_SERVER_DEVICE_FAILURE` (0x04)
- `EX_ACKNOWLEDGE` (0x05)
- `EX_SERVER_DEVICE_BUSY` (0x06)
