@echo off
echo ========================================
echo WAYZE - Smart Traffic Management System
echo ========================================
echo.

echo Checking Flutter installation...
flutter --version
echo.

echo Checking connected devices...
flutter devices
echo.

echo Starting app...
echo.
echo NOTE: If no device is connected, start your Android emulator first!
echo.

flutter run

pause
