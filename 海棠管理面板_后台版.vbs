' ============================================================
'   海棠 QQ 机器人 - 后台启动器 (无窗口)
'   双击即静默启动:NapCat + Gateway + 管理面板
'   只弹一次 UAC 提权,之后所有窗口隐藏
'   2 秒后自动打开浏览器到管理面板
' ============================================================

Set ws  = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

baseDir = fso.GetParentFolderName(WScript.ScriptFullName)
backendBat = baseDir & "\_启动后台.bat"

If Not fso.FileExists(backendBat) Then
    MsgBox "缺少后台启动脚本: " & backendBat & vbCrLf & _
           "请确认 _启动后台.bat 在同目录下", _
           vbCritical, "海棠管理面板"
    WScript.Quit 1
End If

' 静默运行后台批处理(窗口模式 0 = 隐藏)
ws.Run """" & backendBat & """", 0, False
