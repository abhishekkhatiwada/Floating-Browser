# Removes FloatBrowser for the current user.
# Usage:  powershell -ExecutionPolicy Bypass -File uninstall.ps1 [-KeepData]
#   -KeepData   keep your tabs, bookmarks, settings and website logins
param([switch]$KeepData)

Get-Process FloatBrowser -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500

Remove-Item -Recurse -Force (Join-Path $env:LOCALAPPDATA 'Programs\FloatBrowser') -ErrorAction SilentlyContinue
Remove-Item -Force (Join-Path ([Environment]::GetFolderPath('Programs')) 'FloatBrowser.lnk') -ErrorAction SilentlyContinue
Remove-Item -Force (Join-Path ([Environment]::GetFolderPath('Startup')) 'FloatBrowser.lnk') -ErrorAction SilentlyContinue

if (-not $KeepData) {
    Remove-Item -Recurse -Force (Join-Path $env:APPDATA 'FloatBrowser') -ErrorAction SilentlyContinue      # settings, tabs, bookmarks
    Remove-Item -Recurse -Force (Join-Path $env:LOCALAPPDATA 'FloatBrowser') -ErrorAction SilentlyContinue # website data and logins
}

Write-Host "FloatBrowser has been removed."
