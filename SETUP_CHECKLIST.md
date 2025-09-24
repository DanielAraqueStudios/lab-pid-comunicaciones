# 📋 Installation Checklist - PID Control System Setup

## ✅ Completed Steps

- [x] **Node.js Installation** - v22.14.0 ✅
- [x] **Backend Dependencies** - All packages installed successfully ✅
- [x] **IP Address Identified** - 192.168.1.3 ✅

## 🔄 Next Steps Required

### 1. PostgreSQL Installation (REQUIRED)
- [ ] Download PostgreSQL 16 from: https://www.postgresql.org/download/windows/
- [ ] Install with these settings:
  - Port: **5432**
  - Password: **12345678** 
  - Install all components (Server, pgAdmin, Command Line Tools)
- [ ] Run `setup_database.bat` script after installation
- [ ] Verify database creation with test query

### 2. ESP32-S3 Code Configuration (REQUIRED)
- [ ] Open `main.ino` in Arduino IDE
- [ ] Update WiFi credentials:
  ```cpp
  const char* ssid = "YOUR_WIFI_NAME";
  const char* password = "YOUR_WIFI_PASSWORD";
  ```
- [ ] Update server IP address:
  ```cpp
  const char* serverURL = "http://192.168.1.3:3000";
  ```
- [ ] Install Arduino libraries: WebSockets, ArduinoJson, MAX6675
- [ ] Upload code to ESP32-S3

### 3. System Testing (VERIFICATION)
- [ ] Start backend server: `npm start` in backend folder
- [ ] Verify API health: http://localhost:3000/api/health
- [ ] Connect ESP32 and check serial monitor for database responses
- [ ] Test 5-minute data retrieval: http://localhost:3000/api/data/recent/5

## 📱 Quick Commands Reference

### Start Backend Server
```bash
cd backend
npm start
```

### Test Database Connection (after PostgreSQL installation)
```bash
psql -U postgres -h localhost -p 5432 -c "SELECT version();"
```

### Test API Endpoints
```bash
curl http://localhost:3000/api/health
curl http://localhost:3000/api/data/latest
curl http://localhost:3000/api/data/recent/5
```

### Check ESP32 Serial Output (should show):
```
Session ID: SESSION_123456_7890
WiFi conectado!
IP address: 192.168.1.XXX
Sistema iniciado
Backend server: http://192.168.1.3:3000
BD Response [200]: {"success":true,"id":123,"message":"Data inserted successfully"}
```

## 🚨 Troubleshooting

### If PostgreSQL installation fails:
1. Run installer as Administrator
2. Disable antivirus temporarily during installation
3. Check Windows firewall settings for port 5432

### If ESP32 can't connect to server:
1. Verify both devices on same WiFi network
2. Check Windows firewall allows Node.js
3. Verify IP address hasn't changed
4. Check backend server is running on port 3000

### If database connection fails:
1. Verify PostgreSQL service is running (Windows Services)
2. Check password is exactly: 12345678
3. Ensure database `pid_control_system` exists
4. Test with: `psql -U postgres -h localhost -p 5432`

## 📞 Support Information

- **Arduino IDE**: Download from arduino.cc
- **PostgreSQL**: Download from postgresql.org
- **Project Files**: All configuration files ready in project folder
- **Serial Monitor**: 115200 baud rate for ESP32 debugging

## 🎯 Success Criteria

Your system is working when you see:
1. ✅ Backend server shows "Database: connected"
2. ✅ ESP32 shows "BD Response [200]" messages
3. ✅ API returns 5-minute historical data
4. ✅ Temperature control responds to setpoint changes

---

**Next Action**: Please install PostgreSQL following the instructions above, then we'll continue with the complete system setup!