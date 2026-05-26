@echo off
chcp 65001 >nul
title 海棠QQ机器人 - 一键启动
echo.
echo   ╔══════════════════════════════════╗
echo   ║      海棠QQ机器人  一键启动      ║
echo   ╚══════════════════════════════════╝
echo.

set "BASE_DIR=%~dp0"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "NAPCAT_DIR=%BASE_DIR%\NapCat\napcat"
set "CLAWDBOT_DIR=%BASE_DIR%\clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%\.clawdbot-dev"
set "GATEWAY_PORT=18789"
set "NAPCAT_PORT=3001"

:: ─── 检查 Node.js ───────────────────────────────────────────────
where node >nul 2>&1
if %errorlevel% neq 0 (
    echo   [错误] 未找到 Node.js
    pause
    exit /b 1
)

:: ─── 检查关键文件 ────────────────────────────────────────────────
if not exist "%CLAWDBOT_DIR%\dist\entry.js" (
    echo   [错误] 未找到 ClawdBot 构建文件
    echo   请先运行「云端初始化.bat」
    pause
    exit /b 1
)

:: ─── [1/4] 清理残留 lock 文件 ────────────────────────────────────
echo   [1/4] 清理残留 lock 文件...
set "LOCK_FOUND=0"
for %%f in ("%STATE_DIR%\gateway.*.lock" "%BASE_DIR%\.clawdbot\gateway.*.lock") do (
    if exist "%%f" (
        del /f "%%f" >nul 2>&1
        echo         已删除: %%~nxf
        set "LOCK_FOUND=1"
    )
)
if "%LOCK_FOUND%"=="0" echo         无残留 lock 文件

:: ─── [2/4] 杀掉占用端口的残留进程 ──────────────────────────────
echo   [2/4] 清理端口残留进程...
for %%P in (%GATEWAY_PORT% %NAPCAT_PORT%) do (
    for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%%P " ^| findstr "LISTENING"') do (
        if not "%%p"=="0" (
            taskkill /pid %%p /f /t >nul 2>&1
            echo         已终止占用端口 %%P 的进程: PID %%p
        )
    )
)
echo         端口检查完成

:: ─── [3/4] 启动 NapCat ──────────────────────────────────────────
echo   [3/4] 启动 NapCat...
if exist "%NAPCAT_DIR%\launcher.bat" (
    start "NapCat" cmd /c "cd /d "%NAPCAT_DIR%" && launcher.bat"
    echo         NapCat 已在新窗口启动，等待 5 秒...
    timeout /t 5 /nobreak >nul
) else (
    echo   [警告] 未找到 NapCat，跳过
    echo         路径: %NAPCAT_DIR%\launcher.bat
)

:: ─── [4/4] 启动 Gateway ─────────────────────────────────────────
echo   [4/4] 启动 Gateway...
echo.
echo   ══════════════════════════════════════
echo     Gateway 运行中，关闭此窗口即停止
echo     QQ号: [BOT_QQ]  管理员: [ADMIN_QQ]
echo   ══════════════════════════════════════
echo.

set "CLAWDBOT_STATE_DIR=%STATE_DIR%"
cd /d "%CLAWDBOT_DIR%"
node dist/entry.js gateway --dev

echo.
echo   Gateway 已退出 (exit code: %errorlevel%)
echo.
pause
