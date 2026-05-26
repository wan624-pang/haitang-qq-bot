@echo off
chcp 65001 >nul
title 海棠QQ机器人 - 云端初始化
echo.
echo   ╔══════════════════════════════════╗
echo   ║   海棠QQ机器人  云端初始化脚本   ║
echo   ║   首次部署时运行一次即可         ║
echo   ╚══════════════════════════════════╝
echo.

set "BASE_DIR=%~dp0"
:: 去掉末尾反斜杠
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

echo   当前目录: %BASE_DIR%
echo.

:: ─── 检查 Node.js ───────────────────────────────────────────────
echo   [检查] Node.js...
where node >nul 2>&1
if %errorlevel% neq 0 (
    echo   [错误] 未找到 Node.js，请先安装 Node.js v22
    echo   下载地址: https://nodejs.org/dist/v22.14.0/node-v22.14.0-x64.msi
    pause
    exit /b 1
)
for /f "tokens=*" %%v in ('node -v') do echo   [OK] Node.js %%v

:: ─── 配置 npm 淘宝镜像（加速国内下载）─────────────────────────
echo.
echo   [1/5] 配置 npm 镜像源（淘宝）...
call npm config set registry https://registry.npmmirror.com
echo   [OK] npm registry = https://registry.npmmirror.com

:: ─── 安装 pnpm ──────────────────────────────────────────────────
echo.
echo   [2/5] 安装 pnpm...
call npm install -g pnpm
if %errorlevel% neq 0 (
    echo   [错误] pnpm 安装失败
    pause
    exit /b 1
)
for /f "tokens=*" %%v in ('pnpm -v') do echo   [OK] pnpm %%v

:: ─── 安装 ClawdBot 主依赖 ────────────────────────────────────────
echo.
echo   [3/5] 安装 ClawdBot 依赖（较慢，请耐心等待）...
cd /d "%BASE_DIR%\clawdbot-2026.1.24"
call pnpm install --frozen-lockfile
if %errorlevel% neq 0 (
    echo   [警告] frozen-lockfile 失败，尝试普通安装...
    call pnpm install
    if %errorlevel% neq 0 (
        echo   [错误] ClawdBot 依赖安装失败
        pause
        exit /b 1
    )
)
echo   [OK] ClawdBot 依赖安装完成

:: ─── 安装 QQ 插件依赖 ───────────────────────────────────────────
echo.
echo   [4/5] 安装 QQ 插件依赖...
cd /d "%BASE_DIR%\clawdbot-2026.1.24\extensions\qq"
call npm install --omit=dev
if %errorlevel% neq 0 (
    echo   [警告] QQ 插件依赖安装失败，可能影响 QQ 连接
) else (
    echo   [OK] QQ 插件依赖安装完成
)

:: ─── 修正配置文件中的路径（D:\ → 当前盘符路径）─────────────────
echo.
echo   [5/5] 修正配置文件路径...

:: 用 PowerShell 做 JSON 路径替换（处理反斜杠更可靠）
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$baseDir = '%BASE_DIR:\=\\%'; " ^
  "$oldPath = 'D:\\\\qq\\u8038\\u5929\\u673a\\u5668\\u4eba'; " ^
  "$files = Get-ChildItem -Path '%BASE_DIR%' -Filter '*.json' -Recurse -ErrorAction SilentlyContinue; " ^
  "foreach ($f in $files) { " ^
  "  $content = Get-Content $f.FullName -Raw -Encoding UTF8; " ^
  "  if ($content -match [regex]::Escape('D:\\qq')) { " ^
  "    $newContent = $content -replace [regex]::Escape('D:\\qq\\u8038\\u5929\\u673a\\u5668\\u4eba'), $baseDir; " ^
  "    Set-Content $f.FullName -Value $newContent -Encoding UTF8 -NoNewline; " ^
  "    Write-Host ('  已修正: ' + $f.FullName) " ^
  "  } " ^
  "}" 2>nul

:: 用更直接的方式做路径替换
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$base = '%BASE_DIR%'; " ^
  "$baseEsc = [regex]::Escape('D:\qq聊天机器人'); " ^
  "$baseNew = $base; " ^
  "$files = Get-ChildItem -Path '%BASE_DIR%\.clawdbot-dev' -Filter '*.json' -Recurse -EA SilentlyContinue; " ^
  "foreach ($f in $files) { " ^
  "  $c = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8); " ^
  "  if ($c.Contains('D:\qq聊天机器人')) { " ^
  "    $c2 = $c.Replace('D:\qq聊天机器人', $base); " ^
  "    [System.IO.File]::WriteAllText($f.FullName, $c2, [System.Text.Encoding]::UTF8); " ^
  "    Write-Host ('  [OK] 已修正路径: ' + $f.Name) " ^
  "  } " ^
  "}"

echo   [OK] 路径修正完成

:: ─── 清理残留 lock 文件 ─────────────────────────────────────────
for %%f in ("%BASE_DIR%\.clawdbot\gateway.*.lock" "%BASE_DIR%\.clawdbot-dev\gateway.*.lock") do (
    if exist "%%f" (
        del /f "%%f" >nul 2>&1
        echo   [OK] 已清理: %%~nxf
    )
)

:: ─── 完成 ────────────────────────────────────────────────────────
echo.
echo   ╔══════════════════════════════════════╗
echo   ║   初始化完成！                       ║
echo   ║                                      ║
echo   ║   接下来：                           ║
echo   ║   1. 启动 NapCat（launcher.bat）     ║
echo   ║   2. 双击「启动Gateway.bat」         ║
echo   ╚══════════════════════════════════════╝
echo.
pause
