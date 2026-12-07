@echo off
setlocal
cd /d "%~dp0"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$stopped=Get-Service -Name 'postgresql*' -ErrorAction SilentlyContinue | Where-Object Status -ne 'Running'; if ($stopped) { exit 1 } else { exit 0 }"
if errorlevel 1 (
    net session >nul 2>&1
    if errorlevel 1 (
        powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -WorkingDirectory '%~dp0' -Verb RunAs"
        exit /b 0
    )
)

echo Starting NewsPortal...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start.ps1"
if errorlevel 1 (
    echo.
    echo NewsPortal could not start. Review the error above.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$deadline=(Get-Date).AddSeconds(120); do { try { $frontend=Invoke-WebRequest -Uri 'http://localhost:5176' -UseBasicParsing -TimeoutSec 3; $api=Invoke-RestMethod -Uri 'http://localhost:8001/up' -TimeoutSec 3; $public=Invoke-WebRequest -Uri 'http://localhost:3001' -UseBasicParsing -TimeoutSec 3; $socket=Get-NetTCPConnection -State Listen -LocalPort 6002 -ErrorAction SilentlyContinue; if ($frontend.StatusCode -ge 200 -and $api.status -eq 'ok' -and $public.StatusCode -ge 200 -and $socket) { exit 0 } } catch {} Start-Sleep -Seconds 2 } while ((Get-Date) -lt $deadline); exit 1"
if errorlevel 1 (
    echo.
    echo NewsPortal did not become ready. Check the service windows and ensure ports 8001, 5176, 3001, and 6002 are available.
    pause
    exit /b 1
)

start "" "http://localhost:5176"
echo NewsPortal is running at http://localhost:5176
exit /b 0
