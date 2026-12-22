# quick-deploy-usb.ps1 - one-click deploy of the nv-uefi-unlocker USB stick (Windows).
#
# Run it from any folder, as a normal user (no admin needed):
#
#   powershell -ExecutionPolicy Bypass -File .\quick-deploy-usb.ps1
#
# What it does:
#   1. Downloads the official release zip from the upstream GitHub project.
#   2. Verifies the zip's SHA256 against the pinned value below. Stops on mismatch.
#   3. Lists removable FAT32 volumes and asks you to pick one by letter.
#   4. Asks you to type the exact confirmation text before writing anything.
#   5. Runs make-usbroot.ps1 for the NVIDIA GPUs in THIS machine and copies the
#      result onto the chosen stick with -InstallTo.
#   6. Deletes its own temporary work folder when it finishes successfully.
#
# What it never does:
#   - It never formats a volume.
#   - It never deletes files on the stick (the maker only removes files it
#     wrote itself, such as an old tx.ini).
#   - It never picks a drive for you. C: and non-removable drives are refused.
#
# Optional parameters:
#   -Drive E        skip the menu and use E: (still asks for confirmation)
#   -Family 40      pass through to make-usbroot.ps1 (default: detect this machine)
#   -KeepWork       keep the downloaded release folder after success

[CmdletBinding()]
param(
    [string]$Drive = "",
    [string]$Family = "",
    [switch]$KeepWork
)

$ErrorActionPreference = "Stop"

# ---- Pinned release -------------------------------------------------------
$ReleaseVersion = "2.2.1"
$ReleaseUrl     = "https://github.com/physicsdolphin/nv-uefi-unlocker/releases/download/v$ReleaseVersion/nv-uefi-unlocker-v$ReleaseVersion.zip"
$ReleaseSha256  = "581fb4106a884c38f5a3b5049dab4aef88f32c3c396c35744068806eac19584e"

function Write-Step($msg) { Write-Host ""; Write-Host "== $msg" -ForegroundColor Cyan }
function Write-Warn2($msg) { Write-Host "!! $msg" -ForegroundColor Yellow }
function Fail($msg) { Write-Host "XX $msg" -ForegroundColor Red; exit 1 }

# ---- 0. Environment -------------------------------------------------------
Write-Step "Checking PowerShell version"
if ($PSVersionTable.PSVersion.Major -lt 5) { Fail "PowerShell 5 or newer is required." }
Write-Host ("PowerShell " + $PSVersionTable.PSVersion)
# Older PowerShell 5.1 builds default to TLS 1.0/1.1, which GitHub rejects.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

# ---- 1. Download and verify the release -----------------------------------
$WorkDir = Join-Path $env:LOCALAPPDATA "nv-uefi-unlocker-deploy"
$ZipPath = Join-Path $WorkDir "nv-uefi-unlocker-v$ReleaseVersion.zip"
$ExtractDir = Join-Path $WorkDir "release"

Write-Step "Downloading release v$ReleaseVersion"
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
if (Test-Path -LiteralPath $ExtractDir) { Remove-Item -LiteralPath $ExtractDir -Recurse -Force }
Invoke-WebRequest -Uri $ReleaseUrl -OutFile $ZipPath -UseBasicParsing

Write-Step "Verifying SHA256"
$got = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLower()
if ($got -ne $ReleaseSha256) {
    Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
    Fail "Hash mismatch. Expected $ReleaseSha256, got $got. Download discarded; nothing was written to a USB."
}
Write-Host "OK: hash matches the pinned v$ReleaseVersion release."

Write-Step "Extracting release"
Expand-Archive -LiteralPath $ZipPath -DestinationPath $ExtractDir -Force
$makerFile = Get-ChildItem -LiteralPath $ExtractDir -Recurse -Filter "make-usbroot.ps1" | Select-Object -First 1
if (-not $makerFile) { Fail "make-usbroot.ps1 not found inside the release zip." }
$ReleaseDir = $makerFile.DirectoryName
$Maker = $makerFile.FullName
Write-Host "Release folder: $ReleaseDir"

# ---- 2. Pick the USB stick ------------------------------------------------
Write-Step "Looking for removable FAT32 volumes"
$candidates = @(Get-CimInstance Win32_LogicalDisk |
    Where-Object { $_.DriveType -eq 2 -and $_.FileSystem -eq "FAT32" } |
    Sort-Object DeviceID)

if ($candidates.Count -eq 0) {
    Fail "No removable FAT32 volume found. Plug in the USB stick, format it as FAT32 yourself, then run this again."
}

foreach ($c in $candidates) {
    $sizeGB = [math]::Round($c.Size / 1GB, 2)
    $freeGB = [math]::Round($c.FreeSpace / 1GB, 2)
    Write-Host ("  {0}  label='{1}'  size={2} GB  free={3} GB" -f $c.DeviceID, $c.VolumeName, $sizeGB, $freeGB)
}

if ($Drive -eq "") {
    $Drive = (Read-Host "Type the drive letter of the USB stick (for example E)").Trim().TrimEnd(':')
}
$Drive = $Drive.Trim().TrimEnd(':').ToUpper()
if ($Drive -notmatch '^[A-Z]$') { Fail "Not a drive letter: $Drive" }
if ($Drive -eq "C") { Fail "Refusing to use C:." }

$target = $candidates | Where-Object { $_.DeviceID -eq ($Drive + ":") }
if (-not $target) { Fail "$Drive`: is not a removable FAT32 volume from the list above." }

$TargetRoot = $Drive + ":\"

# ---- 3. Explicit confirmation --------------------------------------------
Write-Step "About to copy the unlock files onto $TargetRoot"
Write-Host "Volume label: '$($target.VolumeName)'  size: $([math]::Round($target.Size / 1GB, 2)) GB"
Write-Host "Files on the stick are NOT formatted. The maker only adds or replaces its own files."
Write-Warn2 "Make sure this is the USB stick and not a data drive."
Write-Warn2 "Unlocking is unofficial and runs at your own risk. Read the upstream README first."
$confirm = Read-Host "Type  DEPLOY $Drive  (exactly) to continue, anything else cancels"
if ($confirm -ne ("DEPLOY " + $Drive)) { Write-Host "Cancelled. Nothing was written."; exit 0 }

# ---- 4. Build for this machine and install --------------------------------
Write-Step "Building for this machine's NVIDIA GPUs and installing to $TargetRoot"
$makerArgs = @{ InstallTo = $TargetRoot; NoInstallPrompt = $true }
if ($Family -ne "") { $makerArgs["Family"] = $Family }

Push-Location $ReleaseDir
try {
    & $Maker @makerArgs
    if ($LASTEXITCODE -ne $null -and $LASTEXITCODE -ne 0) { Fail "make-usbroot.ps1 exited with code $LASTEXITCODE" }
} finally {
    Pop-Location
}

# ---- 5. Verify -----------------------------------------------------------
Write-Step "Verifying the stick"
$loader = Join-Path $TargetRoot "EFI\BOOT\BOOTX64.EFI"
if (Test-Path -LiteralPath $loader -PathType Leaf) {
    Write-Host "OK: $loader is present." -ForegroundColor Green
} else {
    Fail "EFI\BOOT\BOOTX64.EFI is missing on $TargetRoot. The build did not finish. Work folder kept at $WorkDir."
}
Get-ChildItem -LiteralPath $TargetRoot -Force | Select-Object Mode, Length, Name | Format-Table -AutoSize

# ---- 6. Clean up our own work folder -------------------------------------
if (-not $KeepWork) {
    Write-Step "Removing temporary work folder"
    # Only remove the folder this script created under LOCALAPPDATA.
    if ($WorkDir -like "*\nv-uefi-unlocker-deploy") {
        Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Removed $WorkDir"
    }
}

Write-Step "Done"
Write-Host "Next steps:"
Write-Host "  1. Turn off Fast Startup (or run powercfg /h off as admin) so shutdown is a real cold boot."
Write-Host "  2. Shut down, plug in the stick, and boot it from the one-time boot menu (UEFI mode)."
Write-Host "  3. The unlock runs before Windows on every cold boot. Repeat this step after each reboot."
