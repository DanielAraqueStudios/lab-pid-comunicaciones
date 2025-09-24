@echo off
echo =====================================
echo Backend Server Test (Without Database)
echo =====================================
echo.
echo This script will start the backend server in test mode
echo to verify Node.js configuration works properly.
echo.
echo The server will show database connection errors until 
echo PostgreSQL is installed, but the API endpoints should 
echo still respond for testing.
echo.
echo Your IP Address: 192.168.1.3
echo Backend will run on: http://192.168.1.3:3000
echo WebSocket will run on: ws://192.168.1.3:8081
echo.
echo Press Ctrl+C to stop the server when testing is complete.
echo.
pause
echo.
echo Starting backend server...
cd backend
npm start