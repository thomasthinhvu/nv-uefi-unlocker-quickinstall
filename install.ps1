# install.ps1 - one-line bootstrap for the nv-uefi-unlocker quick deploy (Windows).
#
# Usage (PowerShell):
#   iwr -useb https://raw.githubusercontent.com/thomasthinhvu/nv-uefi-unlocker-quickinstall/main/install.ps1 | iex
#
# It downloads quick-deploy-usb.ps1 to a temporary file and runs it in a new
# PowerShell process with ExecutionPolicy Bypass, so the policy is not changed.

$ErrorActionPreference = "Stop"

# PowerShell 5.1 defaults to TLS 1.0/1.1, which GitHub rejects.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$DeployUrl = "https://raw.githubusercontent.com/thomasthinhvu/nv-uefi-unlocker-quickinstall/main/quick-deploy-usb.ps1"
$DeployPath = Join-Path $env:TEMP "nv-uefi-unlocker-quick-deploy.ps1"

Write-Host "Downloading quick-deploy-usb.ps1 ..." -ForegroundColor Cyan
Invoke-WebRequest -Uri $DeployUrl -OutFile $DeployPath -UseBasicParsing

Write-Host "Starting quick deploy ..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $DeployPath

Remove-Item -LiteralPath $DeployPath -Force -ErrorAction SilentlyContinue
