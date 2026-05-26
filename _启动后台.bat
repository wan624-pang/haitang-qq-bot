@echo off
chcp 65001 >nul
title 海棠QQ机器人 - 后台启动器
setlocal EnableDelayedExpansion

:: ============================================================
::   被 海棠管理面板_后台版.vbs 调用,所有子进程窗口隐藏
::   仅 NapCat 的 UAC 提权弹窗无法隐藏(Windows 限制)
:: ============================================================

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"
set "NAPCAT_DIR=%BASE_DIR%\NapCat\napcat"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "GATEWAY_PORT=18789"
set "NAPCAT_PORT=3001"
set "PANEL_PORT=9966"

:: ─── 清理 lock 与端口 ────────────────────────────────────────
for %%f in ("%STATE_DIR%\gateway.*.lock" "%BASE_DIR%\.clawdbot\gateway.*.lock") do (
    if exist "%%f" del /f "%%f" >nul 2>&1
)
for %%P in (%GATEWAY_PORT% %PANEL_PORT%) do (
    for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%%P " ^| findstr "LISTENING"') do (
        if not "%%p"=="0" taskkill /pid %%p /f /t >nul 2>&1
    )
)

:: ─── NapCat: 若未在跑则隐藏启动 ──────────────────────────────
set "NAPCAT_RUNNING=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%NAPCAT_PORT% " ^| findstr "LISTENING"') do (
    set "NAPCAT_RUNNING=1"
)
if "!NAPCAT_RUNNING!"=="0" (
    :: NapCat launcher 会自己处理 UAC,这里用 powershell 启动隐藏窗口
    powershell -NoProfile -WindowStyle Hidden -Command ^
      "Start-Process cmd -ArgumentList '/c','\"%NAPCAT_DIR%\launcher-user.bat\"' -WindowStyle Hidden"

    :: 等待 NapCat 上线 (最多 30 秒)
    set "WAIT=0"
    :wait_napcat
    powershell -NoProfile -WindowStyle Hidden -Command "Start-Sleep -Seconds 2"
    set /a WAIT+=2
    set "NAPCAT_OK=0"
    for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%NAPCAT_PORT% " ^| findstr "LISTENING"') do (
        set "NAPCAT_OK=1"
    )
    if "!NAPCAT_OK!"=="0" if !WAIT! lss 30 goto :wait_napcat
)

:: ─── Gateway: 隐藏启动 ──────────────────────────────────────
powershell -NoProfile -WindowStyle Hidden -Command ^
  "Start-Process cmd -ArgumentList '/c','set CLAWDBOT_STATE_DIR=%STATE_DIR% && cd /d \"%CLAWDBOT_DIR%\" && node dist/entry.js gateway --dev' -WindowStyle Hidden"

:: ─── 管理面板: 隐藏启动 ──────────────────────────────────────
powershell -NoProfile -WindowStyle Hidden -Command ^
  "Start-Process node -ArgumentList 'server.js' -WorkingDirectory '%BASE_DIR%' -WindowStyle Hidden"

:: ─── 等管理面板上线后打开浏览器 ───────────────────────────────
set "WAIT=0"
:wait_panel
powershell -NoProfile -WindowStyle Hidden -Command "Start-Sleep -Seconds 1"
set /a WAIT+=1
set "PANEL_OK=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%PANEL_PORT% " ^| findstr "LISTENING"') do (
    set "PANEL_OK=1"
)
if "!PANEL_OK!"=="0" if !WAIT! lss 15 goto :wait_panel

start "" "http://127.0.0.1:%PANEL_PORT%"

endlocal
