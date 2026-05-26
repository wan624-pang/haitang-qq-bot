@echo off
title Haitang - Weixin Only (debug)
setlocal EnableDelayedExpansion

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "GATEWAY_PORT=18789"
set "PANEL_PORT=9966"
set "NODE_DIR=D:\µçÄÔÈí¼þ
odjs"
set "PATH=%NODE_DIR%;%PATH%"

echo ============================================================
echo Haitang Weixin-only launcher (debug)
echo ============================================================
echo BASE_DIR     = %BASE_DIR%
echo CLAWDBOT_DIR = %CLAWDBOT_DIR%
echo STATE_DIR    = %STATE_DIR%
echo NODE_DIR     = %NODE_DIR%
echo.

echo --- cleaning lock files ---
for %%f in ("%STATE_DIR%\gateway.*.lock") do (
  if exist "%%f" (
    echo   removing %%f
    del /f "%%f" >/dev/null 2>&1
  )
)

echo --- killing old gateway/panel on %GATEWAY_PORT%, %PANEL_PORT% ---
for %%P in (%GATEWAY_PORT% %PANEL_PORT%) do (
  for /f "tokens=5" %%p in ('netstat -ano 2^>/dev/null ^| findstr ":%%P " ^| findstr "LISTENING"') do (
    if not "%%p"=="0" (
      echo   killing PID %%p on port %%P
      taskkill /pid %%p /f /t >/dev/null 2>&1
    )
  )
)

echo --- starting gateway (hidden) ---
set "CLAWDBOT_STATE_DIR=%STATE_DIR%"
start "" /B cmd /c "set CLAWDBOT_STATE_DIR=%STATE_DIR% && cd /d "%CLAWDBOT_DIR%" && "%NODE_DIR%
ode.exe" dist/entry.js gateway --dev > "%BASE_DIR%\_gateway_debug.log" 2>&1"

echo --- starting panel (hidden) ---
start "" /B cmd /c "cd /d "%BASE_DIR%" && "%NODE_DIR%
ode.exe" server.js > "%BASE_DIR%\_panel_debug.log" 2>&1"

echo --- waiting up to 25s for ports to come up ---
set "TRIES=0"
:check
ping 127.0.0.1 -n 2 >/dev/null
set /a TRIES+=1
set "GW_OK=0"
set "PNL_OK=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>/dev/null ^| findstr ":%GATEWAY_PORT% " ^| findstr "LISTENING"') do set "GW_OK=1"
for /f "tokens=5" %%p in ('netstat -ano 2^>/dev/null ^| findstr ":%PANEL_PORT% " ^| findstr "LISTENING"') do set "PNL_OK=1"
if "%GW_OK%"=="1" if "%PNL_OK%"=="1" goto :done
if %TRIES% lss 25 goto :check

:done
echo.
echo ============================================================
echo Status:
if "%GW_OK%"=="1" (echo   Gateway  port %GATEWAY_PORT%  OK) else (echo   Gateway  port %GATEWAY_PORT%  FAIL - see _gateway_debug.log)
if "%PNL_OK%"=="1" (echo   Panel    port %PANEL_PORT%   OK) else (echo   Panel    port %PANEL_PORT%   FAIL - see _panel_debug.log)
echo ============================================================
echo.
echo Press any key to close this window.
pause >/dev/null
endlocal
