Set WshShell = WScript.CreateObject("WScript.Shell")
strDesktop = WshShell.SpecialFolders("Desktop")
Set oShellLink = WshShell.CreateShortcut(strDesktop & "\海棠机器人一键启动.lnk")
oShellLink.TargetPath = "D:\qq聊天机器人\一键启动.bat"
oShellLink.WorkingDirectory = "D:\qq聊天机器人"
oShellLink.Description = "海棠QQ机器人一键启动"
oShellLink.IconLocation = "shell32.dll, 15"
oShellLink.Save()
WScript.Echo "快捷方式已创建到桌面！"
WScript.Echo "提示：右键快捷方式 → 属性 → 快捷键，可设置启动热键（如 Ctrl+Alt+H）"
