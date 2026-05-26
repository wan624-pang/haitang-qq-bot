# 海棠 QQ 机器人 - 系统托盘程序
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$BASE_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$PANEL_PORT = 9966
$PANEL_URL = 'http://127.0.0.1:' + $PANEL_PORT
$NAPCAT_PORT = 3001
$GATEWAY_PORT = 18789

# ========== 工具函数 ==========
function Test-Port($port) {
    try {
        $conn = New-Object System.Net.Sockets.TcpClient
        $conn.Connect('127.0.0.1', $port)
        $conn.Close()
        return $true
    } catch {
        return $false
    }
}

function Start-Services {
    $batPath = Join-Path $BASE_DIR '_启动后台.bat'
    if (Test-Path $batPath) {
        Start-Process cmd -ArgumentList '/c', ('"' + $batPath + '"') -WindowStyle Hidden
    }
}

function Open-UI {
    Start-Process $PANEL_URL
}

# ========== 创建图标 ==========
function New-Icon($color) {
    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $brush = New-Object System.Drawing.SolidBrush($color)
    $g.FillEllipse($brush, 2, 2, 28, 28)
    $font = New-Object System.Drawing.Font('Microsoft YaHei', 14, [System.Drawing.FontStyle]::Bold)
    $textBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $g.DrawString([char]0x6D77, $font, $textBrush, 16, 16, $sf)
    $hIcon = $bmp.GetHicon()
    $icon = [System.Drawing.Icon]::FromHandle($hIcon)
    $g.Dispose()
    $bmp.Dispose()
    return $icon
}

$iconGreen  = New-Icon([System.Drawing.Color]::FromArgb(52, 211, 153))
$iconYellow = New-Icon([System.Drawing.Color]::FromArgb(251, 191, 36))
$iconRed    = New-Icon([System.Drawing.Color]::FromArgb(248, 113, 113))

# ========== 托盘菜单 ==========
$menuItemStatus  = New-Object System.Windows.Forms.ToolStripMenuItem('starting...')
$menuItemStatus.Enabled = $false
$sep1 = New-Object System.Windows.Forms.ToolStripSeparator
$menuItemOpen    = New-Object System.Windows.Forms.ToolStripMenuItem('Open Panel')
$menuItemWebUI   = New-Object System.Windows.Forms.ToolStripMenuItem('NapCat WebUI')
$sep2 = New-Object System.Windows.Forms.ToolStripSeparator
$menuItemRestart = New-Object System.Windows.Forms.ToolStripMenuItem('Restart All')
$menuItemStop    = New-Object System.Windows.Forms.ToolStripMenuItem('Stop All')
$sep3 = New-Object System.Windows.Forms.ToolStripSeparator
$menuItemQuit    = New-Object System.Windows.Forms.ToolStripMenuItem('Quit')

$menuItemOpen.add_Click({ Open-UI })
$menuItemWebUI.add_Click({
    try {
        $r = Invoke-RestMethod -Uri ('http://127.0.0.1:' + $PANEL_PORT + '/api/napcat-webui') -TimeoutSec 3
        Start-Process $r.url
    } catch {
        [System.Windows.Forms.MessageBox]::Show('Panel not running', 'HaiTang')
    }
})
$menuItemRestart.add_Click({
    try {
        Invoke-RestMethod -Uri ('http://127.0.0.1:' + $PANEL_PORT + '/api/service/gateway/stop') -Method POST -TimeoutSec 3
        Invoke-RestMethod -Uri ('http://127.0.0.1:' + $PANEL_PORT + '/api/service/napcat/stop') -Method POST -TimeoutSec 3
    } catch {}
    Start-Services
    $notifyIcon.ShowBalloonTip(3000, 'HaiTang', 'Restarting...', [System.Windows.Forms.ToolTipIcon]::Info)
})
$menuItemStop.add_Click({
    try {
        Invoke-RestMethod -Uri ('http://127.0.0.1:' + $PANEL_PORT + '/api/service/gateway/stop') -Method POST -TimeoutSec 3
        Invoke-RestMethod -Uri ('http://127.0.0.1:' + $PANEL_PORT + '/api/service/napcat/stop') -Method POST -TimeoutSec 3
    } catch {}
    $notifyIcon.ShowBalloonTip(3000, 'HaiTang', 'All services stopped', [System.Windows.Forms.ToolTipIcon]::Info)
})
$menuItemQuit.add_Click({
    $notifyIcon.Visible = $false
    [System.Windows.Forms.Application]::Exit()
})

$contextMenu = New-Object System.Windows.Forms.ContextMenuStrip
[void]$contextMenu.Items.AddRange(@($menuItemStatus, $sep1, $menuItemOpen, $menuItemWebUI, $sep2, $menuItemRestart, $menuItemStop, $sep3, $menuItemQuit))

# ========== 托盘图标 ==========
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$notifyIcon.Icon = $iconRed
$notifyIcon.Text = 'HaiTang - Starting'
$notifyIcon.ContextMenuStrip = $contextMenu
$notifyIcon.Visible = $true

$notifyIcon.add_MouseClick({
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        Open-UI
    }
})

# ========== 状态刷新 ==========
function Update-TrayIcon {
    $napcatOk = Test-Port $NAPCAT_PORT
    $gatewayOk = Test-Port $GATEWAY_PORT

    if ($napcatOk -and $gatewayOk) {
        $notifyIcon.Icon = $iconGreen
        $notifyIcon.Text = 'HaiTang - Running'
        $menuItemStatus.Text = '[Running] NapCat + Gateway'
    } elseif (Test-Port $PANEL_PORT) {
        $notifyIcon.Icon = $iconYellow
        $notifyIcon.Text = 'HaiTang - Partial'
        $menuItemStatus.Text = '[Partial] Panel only'
    } else {
        $notifyIcon.Icon = $iconRed
        $notifyIcon.Text = 'HaiTang - Stopped'
        $menuItemStatus.Text = '[Stopped]'
    }
}

# ========== 启动服务 ==========
if (-not (Test-Port $PANEL_PORT)) {
    Start-Services
    $notifyIcon.ShowBalloonTip(5000, 'HaiTang QQ Bot', 'Starting services...', [System.Windows.Forms.ToolTipIcon]::Info)
}

# ========== 定时刷新 ==========
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 5000
$timer.add_Tick({ Update-TrayIcon })
$timer.Start()

Start-Sleep -Seconds 3
Update-TrayIcon

# ========== 主循环 ==========
[System.Windows.Forms.Application]::Run()
