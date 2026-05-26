@echo off
title Weixin QR Login - Haitang

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"
set "CLAWDBOT_STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"

echo ============================================================
echo   Haitang - Weixin QR Login
echo ============================================================
echo.
echo BEFORE you continue, confirm:
echo   1) WeChat version: Android ^>= 8.0.69 or iOS ^>= 8.0.70
echo   2) WeChat - Me - Settings - Plugins: "Weixin ClawBot" exists
echo.
echo NEXT:
echo   - Plugin loads in 20-40 seconds, then a QR code appears
echo   - Scan it with WeChat (each QR expires in ~30s, auto refreshes 3 times)
echo   - After scan, WeChat prompts to confirm starting ClawBot, tap OK
echo.
pause

cd /d "%CLAWDBOT_DIR%"
node dist/entry.js --dev channels login --channel openclaw-weixin

echo.
echo ============================================================
echo Login flow ended (success or timeout). You can close this window.
echo ============================================================
pause
