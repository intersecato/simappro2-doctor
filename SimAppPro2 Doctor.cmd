@echo off
title SimAppPro 2 Doctor
:menu
cls
echo.
echo  =============================================
echo   SimAppPro 2 Doctor (unofficial)
echo  =============================================
echo.
echo   1. Check status of all patches
echo   2. Apply all applicable patches
echo   3. Restore original files from backup
echo   4. List available patches
echo   5. Exit
echo.
choice /c 12345 /n /m "Select an option [1-5]: "
if errorlevel 5 goto :eof
if errorlevel 4 set "ACT=list" & goto :run
if errorlevel 3 set "ACT=restore" & goto :run
if errorlevel 2 set "ACT=apply" & goto :run
if errorlevel 1 set "ACT=check" & goto :run

:run
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0doctor.ps1" -Action %ACT%
echo.
pause
goto :menu
