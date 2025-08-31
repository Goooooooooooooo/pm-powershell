' ----------------------------
' VBScript: 一键启动 PowerShell WPF GUI 并隐藏控制台
' ----------------------------

' 创建 Shell 对象
Set objShell = CreateObject("Wscript.Shell")

' 获取当前脚本目录
Set objFSO = CreateObject("Scripting.FileSystemObject")
scriptPath = objFSO.GetParentFolderName(WScript.ScriptFullName)

' 构建 PowerShell 命令
psCommand = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & scriptPath & "\passwordManager2.ps1"""

' 运行 PowerShell GUI 脚本，隐藏控制台窗口（窗口样式 0 = 隐藏）
' False 表示脚本启动后不等待结束
objShell.Run psCommand, 0, False
Set objShell = Nothing
Set objFSO = Nothing