# ESP32-S3 PID Temperature Control System with Database Integration

## 📋 Project Overview

This project implements a complete PID temperature control system using ESP32-S3 microcontroller with **PostgreSQL database integration** for laboratory communication practices. The system controls temperature using a thermocouple sensor, relay-controlled heater and cooling fan, with real-time monitoring via WebSocket communication and **historical data storage in SQL database**.

## 🎯 Laboratory Requirements

- **Course**: Laboratory of Communications (Laboratorio de Comunicaciones)
- **Program**: Mechatronics Engineering (Ingeniería en Mecatrónica)
- **Semester**: 7th Semester
- **Objective**: Design and implement a PID control system for analog physical variables with **SQL database logging** and **web interface visualization**

## 🏗️ System Architecture

```
┌─────────────┐    WiFi     ┌─────────────┐    HTTP/WS   ┌─────────────┐
│  ESP32-S3   │◄───────────►│   Backend   │◄────────────►│  Database   │
│ PID Control │             │   Server    │             │ PostgreSQL  │
└─────────────┘             └─────────────┘             └─────────────┘
       │                           │                           │
       │ Hardware Control          │ REST API                  │ SQL Queries
       ▼                           ▼                           ▼
┌─────────────┐             ┌─────────────┐             ┌─────────────┐
│ Sensors &   │             │ WebSocket   │             │   5-Min     │
│ Actuators   │             │   Clients   │             │ Historical  │
└─────────────┘             └─────────────┘             └─────────────┘
```

## 🔧 Hardware Specifications

### ESP32-S3 DevKit Specifications

| Parameter | Value |
|-----------|--------|
| **Microcontroller** | ESP32-S3 |
| **CPU** | Dual-core Xtensa LX7 @ 240MHz |
| **Flash Memory** | 16MB |
| **SRAM** | 512KB |
| **WiFi** | 802.11 b/g/n (2.4 GHz) |
| **Bluetooth** | Bluetooth 5.0 LE |
| **Operating Voltage** | 3.3V |
| **Input Voltage** | 5V via USB or 7-12V via VIN |
| **Digital I/O Pins** | 45 |
| **ADC** | 12-bit, up to 20 channels |
| **DAC** | 8-bit, 2 channels |
| **PWM** | 16 channels |
| **SPI** | 4 controllers |
| **I2C** | 2 controllers |
| **UART** | 3 controllers |

## 📌 Pin Configuration & Connections

### Thermocouple Sensor (MAX6675)

| ESP32-S3 Pin | MAX6675 Pin | Function | Description |
|--------------|-------------|----------|-------------|
| **GPIO 12** | SO (MISO) | Data Out | Serial data output from MAX6675 |
| **GPIO 13** | CS | Chip Select | Chip select (active LOW) |
| **GPIO 14** | SCK | Serial Clock | SPI clock signal |
| **3.3V** | VCC | Power | Power supply positive |
| **GND** | GND | Ground | Power supply ground |

```
ESP32-S3        MAX6675 Module
┌─────────┐     ┌──────────────┐
│ GPIO 12 │────▶│ SO (MISO)    │
│ GPIO 13 │────▶│ CS           │
│ GPIO 14 │────▶│ SCK          │
│ 3.3V    │────▶│ VCC          │
│ GND     │────▶│ GND          │
└─────────┘     └──────────────┘
```

### Relay Control Modules

| ESP32-S3 Pin | Relay Module | Function | Description |
|--------------|--------------|----------|-------------|
| **GPIO 25** | IN1 | Heater Control | Controls heating element relay |
| **GPIO 26** | IN2 | Fan Control | Controls cooling fan relay |
| **5V** | VCC | Power | Power supply for relay modules |
| **GND** | GND | Ground | Common ground |

```
ESP32-S3        Relay Modules
┌─────────┐     ┌─────────────────┐
│ GPIO 25 │────▶│ IN1 (Heater)    │
│ GPIO 26 │────▶│ IN2 (Fan)       │
│ 5V      │────▶│ VCC             │
│ GND     │────▶│ GND             │
└─────────┘     └─────────────────┘
```

### Power Supply Connections

| ESP32-S3 Pin | External Supply | Function |
|--------------|-----------------|----------|
| **VIN** | +7-12V DC | External power input (optional) |
| **5V** | +5V DC | 5V output for relay modules |
| **3.3V** | +3.3V DC | 3.3V output for sensors |
| **GND** | Ground | Common ground |

## 🔌 Complete System Wiring Diagram

```
                    ESP32-S3 PINOUT DIAGRAM
                    ┌─────────────────────┐
                    │                     │
                    │      ESP32-S3       │
               3V3  │ 1  ┌─────────┐  44  │ GND
               EN   │ 2  │         │  43  │ GPIO 43
            GPIO 4  │ 3  │ ESP32-S3│  42  │ GPIO 42
            GPIO 5  │ 4  │   S3    │  41  │ GPIO 41
            GPIO 6  │ 5  │         │  40  │ GPIO 40
            GPIO 7  │ 6  └─────────┘  39  │ GPIO 39
               15   │ 7               38  │ GPIO 38
               16   │ 8               37  │ GPIO 37
               17   │ 9               36  │ GPIO 36
               18   │10               35  │ GPIO 35
                8   │11               34  │ (not used)
                3   │12               33  │ GPIO 33
               46   │13   [USB-C]     32  │ GPIO 32
                9   │14               31  │ (not used)
               10   │15               30  │ (not used)
               11   │16               29  │ (not used)
         GPIO 12 ◄ │17               28  │ (not used)
         GPIO 13 ◄ │18               27  │ (not used)
         GPIO 14 ◄ │19               26  │ ◄ GPIO 26 (Fan Relay)
               21   │20               25  │ ◄ GPIO 25 (Heater Relay)
               47   │21               24  │ (not used)
               48   │22               23  │ (not used)
                    └─────────────────────┘
```

## 🏗️ Hardware Architecture

```
┌─────────────┐    SPI     ┌─────────────┐
│ Thermocouple├───────────▶│  MAX6675    │
│   Sensor    │            │  Module     │
└─────────────┘            └─────┬───────┘
                                 │ Digital
                           ┌─────▼───────┐
                           │  ESP32-S3   │
                           │    MCU      │
                           └─┬─────────┬─┘
                             │         │
                    Digital  │         │  Digital
                           ┌─▼─┐     ┌─▼─┐
                           │R1 │     │R2 │
                           │e  │     │e  │
                           │l  │     │l  │
                           │a  │     │a  │
                           │y  │     │y  │
                           └─┬─┘     └─┬─┘
                             │         │
                    ┌────────▼─┐   ┌───▼──┐
                    │ Heater   │   │ Fan  │
                    │ Element  │   │Motor │
                    └──────────┘   └──────┘
```

## 🔧 Required Components

### Software Components
- **PostgreSQL Database** (localhost:5432) - Data storage and historical logging
- **Node.js Backend Server** (port 3000) - REST API and WebSocket server
- **Arduino IDE 2.x** - ESP32-S3 programming environment
- **Required Libraries**: WebSockets, ArduinoJson, MAX6675, HTTPClient

### Core Hardware
- **ESP32-S3 DevKit** (1x) - Main microcontroller with WiFi
- **MAX6675 Thermocouple Module** (1x) - Temperature sensor interface
- **K-Type Thermocouple** (1x) - Temperature probe (-50°C to 200°C)
- **2-Channel Relay Module 5V** (1x) - Actuator control switching

### Actuators
- **Heating Element** (1x) - Heat source (light bulb or resistive heater)
- **Cooling Fan** (1x) - 12V DC fan for cooling

### Power & Connections
- **5V Power Supply** (1x) - For relay modules
- **12V Power Supply** (1x) - For fan and heater
- **Jumper Wires** - Male-to-female and male-to-male
- **Breadboard or PCB** - For connections

## ⚡ Power Requirements

| Component | Voltage | Current | Power |
|-----------|---------|---------|-------|
| ESP32-S3 | 3.3V | 500mA | 1.65W |
| MAX6675 | 3.3V | 50mA | 0.17W |
| Relay Module | 5V | 200mA | 1.0W |
| Cooling Fan | 12V | 300mA | 3.6W |
| Heater Element | 12V | 2A | 24W |
| **TOTAL** | - | - | **~30W** |

## 🎛️ Control Algorithm

### PID Controller Parameters
- **Kp (Proportional)**: 2.0 - Immediate response to error
- **Ki (Integral)**: 0.1 - Eliminates steady-state error
- **Kd (Derivative)**: 0.5 - Reduces overshoot

### Control Logic
```
PID Output > 5°C   → Activate Heater
PID Output < -5°C  → Activate Fan  
-5°C ≤ Output ≤ 5°C → Both OFF (Dead zone)
```

### Sampling Parameters
- **Control Interval**: 1000ms (1 Hz)
- **Data Transmission**: 2000ms (0.5 Hz)
- **Temperature Range**: 0-100°C
- **Default Setpoint**: 25°C

## 📡 Communication & Data Flow

### Real-time Communication
- **WebSocket Server**: Port 8081 for real-time data streaming
- **REST API**: Port 3000 for database operations and control
- **Data Format**: JSON with timestamps and sensor readings

### Database Integration
- **Main Table**: `sensor_data` - Time-series temperature, setpoint, PID values
- **Event Logging**: `system_events` - System state changes and parameter updates  
- **Session Tracking**: `pid_sessions` - Control session management
- **Data Retention**: 30-day automatic cleanup with export capabilities

### JSON Data Structure
```json
{
  "temperature": 25.5,
  "setpoint": 25.0,
  "pid_output": 1.2,
  "pid_kp": 2.0,
  "pid_ki": 0.1,
  "pid_kd": 0.5,
  "heater_state": true,
  "fan_state": false,
  "system_enabled": true,
  "session_id": "SESSION_123456_7890",
  "device_id": "ESP32-S3-001",
  "timestamp": "2025-09-23T10:30:45.123Z"
}
```

### API Endpoints
- `POST /api/data/sensor` - Insert sensor data from ESP32
- `GET /api/data/recent/5` - **Get last 5 minutes** (lab requirement)
- `GET /api/data/latest` - Current system status
- `POST /api/control/setpoint` - Update temperature setpoint
- `POST /api/control/pid` - Update PID parameters
- `GET /api/export/csv` - Export historical data

## 🔧 Installation & Setup

### Quick Start Guide
For complete installation instructions, see **[INSTALLATION.md](INSTALLATION.md)**

### 1. Database Setup
```bash
# Install PostgreSQL (port 5432, password: 12345678)
# Create database and run schema
psql -U postgres -h localhost -p 5432 -d pid_control_system -f database/create_database.sql
```

### 2. Backend Server
```bash
cd backend
npm install
npm start  # Server runs on http://localhost:3000
```

### 3. ESP32-S3 Configuration
1. Install Arduino IDE 2.x and required libraries
2. Update WiFi credentials and server IP in `main.ino`
3. Upload code to ESP32-S3

### 4. Hardware Assembly
1. Connect MAX6675 thermocouple module (SPI: GPIO 12,13,14)
2. Connect relay modules (GPIO 25=heater, GPIO 26=fan)
3. Connect power supplies and actuators
4. Install thermocouple in controlled environment

### 5. System Verification
- Check ESP32 serial output for database connectivity
- Verify API endpoints: `curl http://localhost:3000/api/health`
- Confirm 5-minute data access: `curl http://localhost:3000/api/data/recent/5`

## 🚨 Safety Considerations

### Electrical Safety
- Always disconnect power when making connections
- Use proper gauge wires for high current loads
- Ensure all connections are secure
- Use fuses for overcurrent protection

### Thermal Safety
- Monitor heater temperature to prevent overheating
- Ensure adequate ventilation
- Use thermal protection for heating elements
- Keep flammable materials away from heater

### Software Safety
- Implement temperature limits in software
- Add emergency shutdown functionality
- Monitor for sensor failures
- Include timeout protection

## 🔍 Troubleshooting

### Common Issues

| Problem | Possible Cause | Solution |
|---------|----------------|----------|
| No temperature reading | MAX6675 wiring | Check SPI connections |
| WiFi not connecting | Wrong credentials | Verify SSID/password |
| Relays not switching | Power supply | Check 5V supply to relays |
| Erratic readings | Thermocouple noise | Add filtering/shielding |
| System not responding | WebSocket issue | Check port 81 access |

### Diagnostic Commands
```cpp
// Enable debug output
Serial.begin(115200);

// Check sensor status
if (isnan(currentTemp)) {
  Serial.println("Thermocouple error");
}

// Monitor relay states
Serial.printf("Heater: %s, Fan: %s\n", 
              heaterState ? "ON" : "OFF",
              fanState ? "ON" : "OFF");
```

## 📊 Performance Specifications

- **Temperature Resolution**: 0.25°C (MAX6675 limitation)
- **Control Accuracy**: ±1°C steady-state
- **Response Time**: <30 seconds (depends on thermal mass)
- **Sampling Rate**: 1 Hz
- **Communication Latency**: <100ms over WiFi
- **Operating Range**: 0°C to 100°C

## 🔮 Future Enhancements

- ✅ **SQL database integration** - COMPLETED
- ✅ **Historical data visualization** - COMPLETED  
- ✅ **Multiple sensor support** - COMPLETED
- 🚧 **Web-based user interface** - IN PROGRESS
- 📱 **Mobile app connectivity** - PLANNED
- ☁️ **Cloud data storage** - PLANNED
- 🤖 **Advanced PID auto-tuning** - PLANNED
- 📧 **Email/SMS alerting system** - PLANNED

## ✅ Laboratory Requirements Compliance

| Requirement | Status | Implementation |
|------------|--------|----------------|
| **PID Control System** | ✅ Complete | ESP32-S3 with thermocouple feedback |
| **SQL Database Integration** | ✅ Complete | PostgreSQL with time-series data |
| **5-Minute Historical Data** | ✅ Complete | `recent_5min_data` view and API endpoint |
| **Real-time Visualization** | ✅ Complete | WebSocket streaming + database logging |
| **Remote Setpoint Control** | ✅ Complete | REST API + WebSocket interface |
| **Web Interface** | 🚧 Partial | Backend ready, frontend needed |
| **Data Export** | ✅ Complete | CSV export functionality |

## 📄 License

This project is developed for educational purposes as part of the Mechatronics Engineering laboratory curriculum.

---

**Universidad Nueva Granada**  
**Programa de Ingeniería en Mecatrónica**  
**Laboratorio de Comunicaciones**  
**2025**