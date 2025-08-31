@echo off
:: 一键启动 PowerShell GUI 脚本，隐藏控制台窗口
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0\passwordManager2.ps1"
exit
