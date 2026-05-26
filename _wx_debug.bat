@echo off
title Haitang Weixin Only

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "CLAWDBOT_STATE_DIR=%STATE_DIR%"
set "GATEWAY_PORT=18789"
set "PANEL_PORT=9966"

echo ============================================================
echo Haitang Weixin Only - launcher
echo ============================================================
echo BASE_DIR     = %BASE_DIR%
echo CLAWDBOT_DIR = %CLAWDBOT_DIR%
echo STATE_DIR    = %STATE_DIR%
echo.

echo --- checking node is in PATH ---
where node
if errorlevel 1 (
  echo ERROR: node not found in PATH. Please add D:
odjs to PATH or fix manually.
  echo Press any key to exit.
  pause >/dev/null
  exit /b 1
)
echo.

echo --- cleaning locks ---
del /f /q "%STATE_DIR%\gateway.*.lock" >/dev/null 2>&1

echo --- killing old gateway/panel listeners ---
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":%GATEWAY_PORT% " ^| findstr LISTENING') do (
  echo   killing PID %%p on %GATEWAY_PORT%
  taskkill /pid %%p /f >/dev/null 2>&1
)
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":%PANEL_PORT% " ^| findstr LISTENING') do (
  echo   killing PID %%p on %PANEL_PORT%
  taskkill /pid %%p /f >/dev/null 2>&1
)

echo --- starting gateway (minimized window, will stay open) ---
start "Gateway" /MIN cmd /k "cd /d ""%CLAWDBOT_DIR%"" && node dist\entry.js gateway --dev"

echo --- starting panel (minimized window, will stay open) ---
start "Panel" /MIN cmd /k "cd /d ""%BASE_DIR%"" && node server.js"

echo --- waiting up to 25s for ports ---
set "TRIES=0"
:check
ping 127.0.0.1 -n 2 >/dev/null
set /a TRIES+=1
set "GW_OK=0"
set "PNL_OK=0"
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":%GATEWAY_PORT% " ^| findstr LISTENING') do set "GW_OK=1"
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":%PANEL_PORT% " ^| findstr LISTENING') do set "PNL_OK=1"
if "%GW_OK%"=="1" if "%PNL_OK%"=="1" goto done
if %TRIES% lss 25 goto check

:done
echo.
echo ============================================================
if "%GW_OK%"=="1" (echo   Gateway port %GATEWAY_PORT% : OK) else (echo   Gateway port %GATEWAY_PORT% : FAIL - see minimized Gateway window for error)
if "%PNL_OK%"=="1" (echo   Panel   port %PANEL_PORT%  : OK) else (echo   Panel   port %PANEL_PORT%  : FAIL - see minimized Panel window for error)
echo ============================================================
echo.
echo Press any key to close this window. The Gateway and Panel windows stay running.
pause >/dev/null
