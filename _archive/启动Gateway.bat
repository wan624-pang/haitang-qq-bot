@echo off
chcp 65001 >nul
title ClawdBot Gateway (QQ)
echo.
echo   ClawdBot Gateway 启动脚本
echo   ===========================
echo.

:: ========== 所有路径基于本脚本所在目录，无需修改 ==========
set "BASE_DIR=%~dp0"
set "CLAWDBOT_DIR=%BASE_DIR%clawdbot-2026.1.24"
set "STATE_DIR=%BASE_DIR%.clawdbot-dev"
set "GATEWAY_PORT=18789"
set "NAPCAT_PORT=3001"
:: =========================================================

:: ---------- 检查 Node.js ----------
where node >nul 2>&1
if %errorlevel% neq 0 (
    echo   [错误] 未找到 Node.js，请先安装 Node.js
    pause
    exit /b 1
)

:: ---------- 检查 clawdbot 本地构建版 ----------
:: 重要：必须用本文件夹内的 clawdbot-2026.1.24 启动
:: npm 全局安装的 clawdbot 没有 QQ 插件，用它启动会报错：
::   "plugins.entries.qq: plugin not found: qq"
::   "channels.qq: unknown channel id: qq"
:: 所以绝对不能用 "clawdbot gateway --dev" 命令启动！
if not exist "%CLAWDBOT_DIR%\dist\entry.js" (
    echo   [错误] 未找到 ClawdBot 本地构建版: %CLAWDBOT_DIR%\dist\entry.js
    echo   注意: 不能用 npm 全局的 clawdbot 命令启动，因为没有 QQ 插件！
    pause
    exit /b 1
)

:: ---------- [1/5] 清理残留 lock 文件 ----------
echo   [1/5] 清理残留 lock 文件...
set "LOCK_FOUND=0"
for %%f in ("%STATE_DIR%\gateway.*.lock") do (
    if exist "%%f" (
        del /f "%%f" >nul 2>&1
        echo         已删除: %%~nxf
        set "LOCK_FOUND=1"
    )
)
if "%LOCK_FOUND%"=="0" echo         无残留 lock 文件

:: ---------- [2/5] 杀掉占用 Gateway 端口的残留进程 ----------
echo   [2/5] 检查端口 %GATEWAY_PORT% 上的残留进程...
set "KILLED=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%GATEWAY_PORT% " ^| findstr "LISTENING"') do (
    if not "%%p"=="0" (
        taskkill /pid %%p /f /t >nul 2>&1
        echo         已终止占用端口 %GATEWAY_PORT% 的进程: PID %%p
        set "KILLED=1"
    )
)
if "%KILLED%"=="0" echo         端口 %GATEWAY_PORT% 无残留进程

:: ---------- [3/5] 再次清理 lock 文件（杀进程后可能新产生）----------
for %%f in ("%STATE_DIR%\gateway.*.lock") do (
    if exist "%%f" (
        del /f "%%f" >nul 2>&1
        echo         已补充清理: %%~nxf
    )
)

:: ---------- [4/5] 检查 NapCat 是否在运行 ----------
echo   [4/5] 检查 NapCat (端口 %NAPCAT_PORT%)...
set "NAPCAT_OK=0"
for /f "tokens=5" %%p in ('netstat -ano 2^>nul ^| findstr ":%NAPCAT_PORT% " ^| findstr "LISTENING"') do (
    set "NAPCAT_OK=1"
)
if "%NAPCAT_OK%"=="1" (
    echo         NapCat 正在运行
) else (
    echo         [警告] NapCat 未运行！Gateway 启动后将无法连接 QQ
    echo         请先启动 NapCat，或在管理面板中启动
    echo.
    set /p "CONTINUE=  是否继续启动 Gateway？(Y/N): "
    if /i not "%CONTINUE%"=="Y" (
        echo   已取消
        pause
        exit /b 0
    )
)

:: ---------- [5/5] 启动 Gateway ----------
echo   [5/5] 启动 Gateway...
echo.
echo   ======================================
echo     使用本地构建版: %CLAWDBOT_DIR%
echo     配置目录: %STATE_DIR%
echo     关闭此窗口即停止 Gateway
echo   ======================================
echo.

set "CLAWDBOT_STATE_DIR=%STATE_DIR%"
cd /d "%CLAWDBOT_DIR%"
node dist/entry.js gateway --dev

echo.
echo   Gateway 已退出 (exit code: %errorlevel%)
echo.
echo   如果 Gateway 异常退出，请检查:
echo   1. NapCat 是否在运行
echo   2. DeepSeek API Key 是否有效
echo   3. 网络是否正常
echo.
pause
