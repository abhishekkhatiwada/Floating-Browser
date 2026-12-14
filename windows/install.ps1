# Builds FloatBrowser and installs it for the current user.
# Usage (from this folder):  powershell -ExecutionPolicy Bypass -File install.ps1 [-Startup]
#   -Startup   also start FloatBrowser when you sign in to Windows
param([switch]$Startup)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
    Write-Host "The .NET 8 SDK is needed to build FloatBrowser." -ForegroundColor Yellow
    Write-Host "Install it with:  winget install Microsoft.DotNet.SDK.8"
    Write-Host "or download it from https://dotnet.microsoft.com/download/dotnet/8.0, then open a new terminal and run this script again."
    exit 1
}

$installDir = Join-Path $env:LOCALAPPDATA 'Programs\FloatBrowser'
$runtime = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'win-arm64' } else { 'win-x64' }

# Quit a running copy so its files can be replaced.
Get-Process FloatBrowser -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500

Write-Host "Building FloatBrowser ($runtime)..."
dotnet publish FloatBrowser.csproj -c Release -r $runtime --self-contained true `
    -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
    -o $installDir
if ($LASTEXITCODE -ne 0) { throw "Build failed." }

$exe = Join-Path $installDir 'FloatBrowser.exe'
$shell = New-Object -ComObject WScript.Shell

function New-Shortcut($path) {
    $s = $shell.CreateShortcut($path)
    $s.TargetPath = $exe
    $s.WorkingDirectory = $installDir
    $s.IconLocation = "$exe,0"
    $s.Description = 'Always-on-top mini browser'
    $s.Save()
}

$startMenu = Join-Path ([Environment]::GetFolderPath('Programs')) 'FloatBrowser.lnk'
New-Shortcut $startMenu
Write-Host "Added FloatBrowser to the Start menu."

if ($Startup) {
    New-Shortcut (Join-Path ([Environment]::GetFolderPath('Startup')) 'FloatBrowser.lnk')
    Write-Host "FloatBrowser will start when you sign in."
}

Write-Host "Installed to $installDir" -ForegroundColor Green
Start-Process $exe
