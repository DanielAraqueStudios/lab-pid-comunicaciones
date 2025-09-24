@echo off
echo =====================================
echo PostgreSQL Installation Helper
echo =====================================
echo.
echo This script will help you configure PostgreSQL 17
echo with the correct configuration for the PID Control System.
echo.
echo Required Settings:
echo - Port: 5432
echo - Password: 12345678
echo - Database: pid_control_system
echo.
echo Please follow these steps:
echo.
echo 1. You already have PostgreSQL 17 installed ✅
echo 2. If not configured yet, ensure these settings:
echo    - Port: 5432 (default)
echo    - Superuser password: 12345678
echo    - All components installed (PostgreSQL Server, pgAdmin 4, Command Line Tools)
echo 3. Make sure PostgreSQL 17 bin directory is in your PATH:
echo    - Typical location: C:\Program Files\PostgreSQL\17\bin\
echo.
echo 4. After installation, this script will help create the database
echo.
pause
echo.
echo Checking if PostgreSQL is installed...
where psql >nul 2>&1
if %errorlevel% == 0 (
    echo ✅ PostgreSQL found!
    echo Current version:
    psql --version
    echo.
    echo Creating database...
    echo Please enter the postgres password when prompted (12345678)
    psql -U postgres -h localhost -p 5432 -c "CREATE DATABASE pid_control_system;"
    echo.
    echo Database created! Now creating tables...
    psql -U postgres -h localhost -p 5432 -d pid_control_system -f database\create_database.sql
    echo.
    echo ✅ Database setup complete!
) else (
    echo ❌ PostgreSQL not found!
    echo Please install PostgreSQL first following the steps above.
    echo After installation, add PostgreSQL to your PATH or run this script from PostgreSQL bin directory.
    echo.
    echo Typical PostgreSQL bin location:
    echo C:\Program Files\PostgreSQL\17\bin\
)
echo.
pause