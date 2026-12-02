@echo off
rem YT Lyrics Overlay uninstall. Removes the auto-update task and the installed folder.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\YT-Lyrics-Overlay\updater\uninstall.ps1"
if errorlevel 1 powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1"
echo.
pause
