@echo off
chcp 65001 >nul
title 海棠QQ机器人 - 管理面板
setlocal EnableDelayedExpansion

:: ============================================================
::   海棠 QQ 机器人 - 一键全启动管理面板
::   双击即启动: NapCat + Gateway + 管理面板 + 浏览器
::   关闭本窗口仅关闭管理面板,NapCat 和 Gateway 独立运行
:: ============================================================

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"
set "NAPCAT_DIR=%BASE_DIR%\NapCat\napcat"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "GATEWAY_PORT=18789"
set "NAPCAT_PORT=3001"
set "PANEL_PORT=9966"

echo.
echo   ╔══════════════════════════════════════╗
echo   ║   海棠QQ机器人  一键启动             ║
echo   ╚══════════════════════════════════════╝
echo.

:: ─── 检查 Node.js ─────────────────────────────────────────────
where node >nul 2>&1
if errorlevel 1 (
    echo   [错误] 未找到 Node.js,请先安装 Node.js v22+
    pause
    exit /b 1
)

:: ─── 检查关键文件 ────────────────────────────────────────────
if not exist "%CLAWDBOT_DIR%\dist\entry.js" (
    echo   [错误] 缺少 Gateway 文件: %CLAWDBOT_DIR%\dist\entry.js
    pause
    exit /b 1
)
if not exist "%NAPCAT_DIR%\launcher.bat" (
    echo   [错误] 缺少 NapCat: %NAPCAT_DIR%\launcher.bat
    pause
    exit /b 1
)
if not exist "%BASE_DIR%\server.js" (
    echo   [错误] 缺少管理面板: %BASE_DIR%\server.js
    pause
    exit /b 1
)

:: ─── [1/5] 清理残留 lock 与端口残留 ──────────────────────────
echo   [1/5] 清理残留 lock 与端口...
for %%f in ("%STATE_DIR%\gateway.*.lock" "%BASE_DIR%\.clawdbot\gateway.*.lock") do (
    if exist "%%f" del /f "%%f" >nul 2>&1
)
for %%P in (%GATEWAY_PORT% %PANEL_PORT%) do (
    for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%%P " ^| findstr "LISTENING"') do (
        if not "%%p"=="0" (
            taskkill /pid %%p /f /t >nul 2>&1
            echo         已终止占用端口 %%P 的进程: PID %%p
        )
    )
)

:: ─── [2/5] 检查 NapCat 是否已在运行 ──────────────────────────
echo   [2/5] 检查 NapCat 状态...
set "NAPCAT_RUNNING=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%NAPCAT_PORT% " ^| findstr "LISTENING"') do (
    set "NAPCAT_RUNNING=1"
)

if "!NAPCAT_RUNNING!"=="1" (
    echo         NapCat 已在运行,跳过启动
) else (
    echo         NapCat 未运行,正在启动...
    echo         [提示] 系统会弹出 UAC 提权窗口,请点击「是」
    start "NapCat" cmd /k "cd /d "%NAPCAT_DIR%" && launcher.bat"
    echo         等待 NapCat 上线 (最多 30 秒)...
    set "WAIT=0"
    :wait_napcat
    timeout /t 2 /nobreak >nul
    set /a WAIT+=2
    set "NAPCAT_OK=0"
    for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%NAPCAT_PORT% " ^| findstr "LISTENING"') do (
        set "NAPCAT_OK=1"
    )
    if "!NAPCAT_OK!"=="1" (
        echo         NapCat 已上线 (等待 !WAIT! 秒)
    ) else (
        if !WAIT! lss 30 goto :wait_napcat
        echo         [警告] NapCat 30 秒内未监听 %NAPCAT_PORT% 端口
        echo         可能原因: 1) 还在扫码 2) 启动失败 — 请查看 NapCat 窗口
    )
)

:: ─── [3/5] 启动 Gateway ─────────────────────────────────────
echo   [3/5] 启动 Gateway...
set "CLAWDBOT_STATE_DIR=%STATE_DIR%"
start "Gateway" cmd /k "cd /d "%CLAWDBOT_DIR%" && set "CLAWDBOT_STATE_DIR=%STATE_DIR%" && node dist/entry.js gateway --dev"

:: ─── [4/5] 打开浏览器 ──────────────────────────────────────
echo   [4/5] 打开浏览器...
timeout /t 2 /nobreak >nul
start "" "http://127.0.0.1:%PANEL_PORT%"

:: ─── [5/5] 启动管理面板(前台,本窗口) ────────────────────────
echo   [5/5] 启动管理面板 (端口 %PANEL_PORT%)...
echo.
echo   ════════════════════════════════════════
echo     管理面板: http://127.0.0.1:%PANEL_PORT%
echo     关闭本窗口仅停止管理面板
echo     NapCat / Gateway 在各自窗口中运行
echo   ════════════════════════════════════════
echo.
cd /d "%BASE_DIR%"
node server.js

echo.
echo   管理面板已退出 (exit code: %errorlevel%)
pause
endlocal
