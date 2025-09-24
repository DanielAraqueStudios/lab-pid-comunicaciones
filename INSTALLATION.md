# 🚀 Installation Guide - ESP32-S3 PID Control System with Database

This guide will help you set up the complete system including PostgreSQL database, Node.js backend server, and ESP32-S3 integration.

## 📋 Prerequisites

### Software Requirements
- **PostgreSQL 14+** (port 5432, password: 12345678)
- **Node.js 16+** with npm
- **Arduino IDE 2.x** 
- **Git** (optional)

### Hardware Requirements
- ESP32-S3 DevKit
- MAX6675 thermocouple module
- K-type thermocouple sensor
- 2-channel relay module (5V)
- Heating element (bulb/resistor)
- Cooling fan (12V)
- Power supplies (5V, 12V)
- Jumper wires and breadboard

## 🗄️ Step 1: Database Setup

### 1.1 Install PostgreSQL
```bash
# Windows: Download from https://www.postgresql.org/download/windows/
# During installation, set password to: 12345678
# Default port: 5432
```

### 1.2 Create Database
```bash
# Open Command Prompt as Administrator
psql -U postgres -h localhost -p 5432

# In PostgreSQL prompt:
CREATE DATABASE pid_control_system;
\q
```

### 1.3 Execute Database Schema
```bash
# Navigate to project folder
cd "C:\Users\danie\OneDrive - unimilitar.edu.co\Documentos\UNIVERSIDADDDDDDDDDDDDDDDDDDDDDDDDDD\MECATRÓNICA\SEXTO SEMESTRE\LAB COMUNICACIONES\lab control pid"

# Execute database creation script
psql -U postgres -h localhost -p 5432 -d pid_control_system -f database/create_database.sql
```

### 1.4 Verify Database Installation
```bash
psql -U postgres -h localhost -p 5432 -d pid_control_system

# Check tables
\dt

# Check sample data
SELECT COUNT(*) FROM sensor_data;

# Exit
\q
```

## 🌐 Step 2: Backend Server Setup

### 2.1 Install Node.js
```bash
# Download from: https://nodejs.org/
# Install LTS version (16.x or higher)
# Verify installation:
node --version
npm --version
```

### 2.2 Install Dependencies
```bash
# Navigate to backend folder
cd backend

# Install all dependencies
npm install

# Expected packages installed:
# - express (web framework)
# - pg (PostgreSQL client)
# - ws (WebSocket server)
# - cors, helmet (security)
# - joi (validation)
# - dotenv (environment variables)
```

### 2.3 Configure Environment
```bash
# The .env file is already created in database folder
# Verify configuration:
type ..\database\.env
```

### 2.4 Start Backend Server
```bash
# In backend folder
npm start

# Expected output:
# 🚀 PID Control System Backend Server Started
# 🌐 HTTP API Server: http://localhost:3000
# 📡 WebSocket Server: ws://localhost:8081
# 🗄️ Database: pid_control_system@localhost:5432
```

### 2.5 Test Backend API
```bash
# Open another Command Prompt
# Test health endpoint
curl http://localhost:3000/api/health

# Expected response:
# {"status":"healthy","timestamp":"2025-09-23T...","database":"connected","websocket_clients":0}
```

## 📱 Step 3: ESP32-S3 Setup

### 3.1 Arduino IDE Setup
```bash
# 1. Install Arduino IDE 2.x from https://www.arduino.cc/en/software
# 2. Add ESP32 board package:
#    File → Preferences → Additional Board Manager URLs:
#    https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json
# 3. Install ESP32 boards: Tools → Board Manager → Search "ESP32" → Install
```

### 3.2 Install Required Libraries
```bash
# In Arduino IDE: Tools → Manage Libraries
# Install these libraries:
# 1. WebSockets by Markus Sattler (v2.3.6+)
# 2. ArduinoJson by Benoit Blanchon (v6.21.0+)
# 3. MAX6675 library by Adafruit (v1.1.0+)
```

### 3.3 Configure ESP32 Code
1. Open `main.ino` in Arduino IDE
2. Update WiFi credentials:
   ```cpp
   const char* ssid = "YOUR_WIFI_NAME";
   const char* password = "YOUR_WIFI_PASSWORD";
   ```
3. Update server URL with your computer's IP:
   ```cpp
   const char* serverURL = "http://192.168.1.XXX:3000"; // Replace XXX with your IP
   ```

### 3.4 Find Your Computer's IP Address
```bash
# Windows Command Prompt:
ipconfig | findstr IPv4

# Example output:
# IPv4 Address. . . . . . . . . . . : 192.168.1.105
```

### 3.5 Upload Code to ESP32-S3
```bash
# 1. Connect ESP32-S3 via USB
# 2. Select board: Tools → Board → ESP32 Arduino → ESP32S3 Dev Module
# 3. Select port: Tools → Port → (select your COM port)
# 4. Upload: Sketch → Upload (Ctrl+U)
```

## 🔌 Step 4: Hardware Connections

### 4.1 MAX6675 Thermocouple Module
```
ESP32-S3    →    MAX6675
GPIO 12     →    SO (MISO)
GPIO 13     →    CS
GPIO 14     →    SCK
3.3V        →    VCC
GND         →    GND
```

### 4.2 Relay Module
```
ESP32-S3    →    Relay Module
GPIO 25     →    IN1 (Heater)
GPIO 26     →    IN2 (Fan)
5V          →    VCC
GND         →    GND
```

### 4.3 Power Connections
```
ESP32-S3: USB power (5V) or VIN (7-12V)
Relays: 5V from ESP32-S3
Heater: 12V supply through relay NO/COM
Fan: 12V supply through relay NO/COM
```

## 🧪 Step 5: System Testing

### 5.1 Start All Components
```bash
# Terminal 1: Start backend server
cd backend
npm start

# Terminal 2: Monitor ESP32 (Arduino IDE Serial Monitor)
# Set baud rate to 115200

# Expected ESP32 output:
# Session ID: SESSION_12345_6789
# WiFi conectado!
# IP address: 192.168.1.XXX
# Sistema iniciado
# Backend server: http://192.168.1.105:3000
```

### 5.2 Test Database Integration
```bash
# Check if ESP32 is sending data to database
# Terminal 3:
psql -U postgres -h localhost -p 5432 -d pid_control_system

SELECT COUNT(*) FROM sensor_data WHERE timestamp >= NOW() - INTERVAL '5 minutes';

# Should show increasing count every 5 seconds
```

### 5.3 Test API Endpoints
```bash
# Get latest sensor data
curl http://localhost:3000/api/data/latest

# Get recent 5-minute data
curl http://localhost:3000/api/data/recent/5

# Get system info
curl http://localhost:3000/api/system/info
```

### 5.4 Test WebSocket Connection
```bash
# Use a WebSocket client or browser console:
# ws://localhost:8081

# You should receive real-time sensor data updates
```

## 📊 Step 6: Data Verification

### 6.1 Check Database Tables
```sql
-- Connect to database
psql -U postgres -h localhost -p 5432 -d pid_control_system

-- Check sensor data
SELECT * FROM sensor_data ORDER BY timestamp DESC LIMIT 10;

-- Check system events
SELECT * FROM system_events ORDER BY timestamp DESC LIMIT 10;

-- Get recent 5-minute data (lab requirement)
SELECT * FROM recent_5min_data;
```

### 6.2 Export Data (CSV)
```bash
# Export last 24 hours of data
curl "http://localhost:3000/api/export/csv?hours=24" -o pid_data.csv
```

## 🔧 Step 7: Configuration & Tuning

### 7.1 PID Parameters
```bash
# Test PID tuning via API
curl -X POST http://localhost:3000/api/control/pid \
  -H "Content-Type: application/json" \
  -d '{"kp": 2.5, "ki": 0.15, "kd": 0.6}'
```

### 7.2 Setpoint Changes
```bash
# Change setpoint via API
curl -X POST http://localhost:3000/api/control/setpoint \
  -H "Content-Type: application/json" \
  -d '{"setpoint": 30.0}'
```

### 7.3 System Monitoring
```bash
# Monitor system events
curl http://localhost:3000/api/events/20

# Check system statistics
curl http://localhost:3000/api/system/info
```

## 🚨 Troubleshooting

### Database Issues
```bash
# Check PostgreSQL service
# Windows: Services → postgresql-x64-14

# Test connection
psql -U postgres -h localhost -p 5432 -c "SELECT version();"

# Reset database
DROP DATABASE pid_control_system;
CREATE DATABASE pid_control_system;
# Re-run create_database.sql
```

### Backend Server Issues
```bash
# Check Node.js version
node --version  # Should be 16+

# Check dependencies
npm list

# Restart with debug
DEBUG=true npm start
```

### ESP32 Issues
```bash
# Check WiFi connection
# Serial Monitor should show: "WiFi conectado!"

# Check server connectivity
# Serial Monitor should show: "BD Response [200]: ..."

# If HTTP errors, verify:
# 1. Computer firewall settings
# 2. IP address in ESP32 code
# 3. Backend server running
```

### Hardware Issues
```bash
# Check thermocouple reading
# Serial Monitor should show temperature values, not "nan" or "Error"

# Check relay operation
# Listen for relay clicking sounds when heater/fan activate

# Verify pin connections match the pinout in code
```

## 📈 Expected Results

### Database Data Flow
1. ESP32 reads temperature every 1 second
2. ESP32 sends data to database every 5 seconds
3. Database stores timestamp, temperature, setpoint, PID values
4. API provides access to recent 5-minute data (lab requirement)

### Performance Metrics
- **Control Loop**: 1 Hz (1 second)
- **Database Logging**: 0.2 Hz (5 seconds)
- **WebSocket Updates**: 0.5 Hz (2 seconds)
- **Data Retention**: 30 days automatic cleanup

### System Integration
- ✅ ESP32-S3 PID controller
- ✅ PostgreSQL database with time-series data
- ✅ Node.js backend with REST API
- ✅ WebSocket real-time communication
- ✅ Historical data storage and retrieval
- ✅ 5-minute data visualization capability

## 🎯 Success Criteria

Your system is working correctly if:

1. **ESP32 Serial Monitor shows**:
   - WiFi connected with IP address
   - Temperature readings (not NaN)
   - Database responses [200]
   - PID control activation

2. **Backend Server shows**:
   - Database connected
   - WebSocket clients count
   - HTTP API endpoints responding

3. **Database contains**:
   - Growing sensor_data table
   - Recent 5-minute data in recent_5min_data view
   - System events logged

4. **API Responses work**:
   - `/api/health` returns healthy status
   - `/api/data/recent/5` returns last 5 minutes
   - `/api/data/latest` returns current reading

## 🏆 Next Steps

With the database integration complete, you can now:

1. **Create Web Interface** - HTML/JavaScript dashboard
2. **Add Real-time Graphs** - Chart.js visualization  
3. **Implement Alerts** - Email/SMS notifications
4. **Mobile App** - React Native or Flutter
5. **Advanced Analytics** - Data analysis and reporting

Your system now meets the core laboratory requirements:
- ✅ PID control system
- ✅ Database logging with timestamps
- ✅ 5-minute historical data access
- ✅ Real-time monitoring capability

---

**Universidad Nueva Granada**  
**Programa de Ingeniería en Mecatrónica**  
**Laboratorio de Comunicaciones - 2025**