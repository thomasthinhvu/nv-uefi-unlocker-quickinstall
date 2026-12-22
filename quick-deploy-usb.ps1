# quick-deploy-usb.ps1 - one-click deploy of the nv-uefi-unlocker USB stick.
#
# Put this file NEXT TO make-usbroot.ps1 in the extracted release folder
# (the folder that also holds EFI\, LICENSE and SHA256SUMS.txt), then run:
#
#   powershell -ExecutionPolicy Bypass -File .\quick-deploy-usb.ps1
#
# What it does:
#   1. Checks the release folder and verifies SHA256SUMS.txt for the files it has.
#   2. Lists removable FAT32 volumes and asks you to pick one by letter.
#   3. Asks you to type the exact confirmation text before writing anything.
#   4. Runs make-usbroot.ps1 for THIS machine's NVIDIA GPUs and copies the
#      result onto the chosen stick with -InstallTo.
#
# What it never does:
#   - It never formats a volume.
#   - It never deletes files on the stick (the maker only removes files it
#     wrote itself, such as an old tx.ini).
#   - It never picks a drive for you. C: and non-removable drives are refused.
#
# Optional parameters:
#   -Drive E        skip the menu and use E: (still asks for confirmation)
#   -Family 40      pass through to make-usbroot.ps1 (default: detect locally)

[CmdletBinding()]
param(
    [string]$Drive = "",
    [string]$Family = ""
)

$ErrorActionPreference = "Stop"

function Write-Step($msg) { Write-Host ""; Write-Host "== $msg" -ForegroundColor Cyan }
function Write-Warn2($msg) { Write-Host "!! $msg" -ForegroundColor Yellow }
function Fail($msg) { Write-Host "XX $msg" -ForegroundColor Red; exit 1 }

# ---- 0. Basic environment -------------------------------------------------
Write-Step "Checking PowerShell version"
if ($PSVersionTable.PSVersion.Major -lt 5) { Fail "PowerShell 5 or newer is required." }
Write-Host ("PowerShell " + $PSVersionTable.PSVersion)

# ---- 1. Release folder ----------------------------------------------------
$ReleaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Maker = Join-Path $ReleaseDir "make-usbroot.ps1"
Write-Step "Checking release folder: $ReleaseDir"
if (-not (Test-Path -LiteralPath $Maker)) {
    Fail "make-usbroot.ps1 not found next to this script. Copy this script into the extracted release folder."
}

$SumsFile = Join-Path $ReleaseDir "SHA256SUMS.txt"
if (Test-Path -LiteralPath $SumsFile) {
    $bad = 0; $checked = 0
    foreach ($line in Get-Content -LiteralPath $SumsFile) {
        if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
            $want = $matches[1].ToLower()
            $rel  = $matches[2]
            $full = Join-Path $ReleaseDir $rel
            if (Test-Path -LiteralPath $full -PathType Leaf) {
                $got = (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash.ToLower()
                $checked++
                if ($got -ne $want) { $bad++; Write-Warn2 "HASH MISMATCH: $rel" }
            }
        }
    }
    Write-Host "Checked $checked file(s) against SHA256SUMS.txt; mismatches: $bad"
    if ($bad -gt 0) { Fail "Hash mismatch. Re-download the release zip and extract it again." }
} else {
    Write-Warn2 "SHA256SUMS.txt not found; skipping hash check."
}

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
Write-Host "Files on the stick are NOT formatted. The maker only adds/replaces its own files."
Write-Warn2 "Make sure this is the USB stick and not a data drive."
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
    Fail "EFI\BOOT\BOOTX64.EFI is missing on $TargetRoot. The build did not finish."
}
Get-ChildItem -LiteralPath $TargetRoot -Force | Select-Object Mode, Length, Name | Format-Table -AutoSize

Write-Step "Done"
Write-Host "Next steps:"
Write-Host "  1. Turn off Fast Startup (or run powercfg /h off as admin) so shutdown is a real cold boot."
Write-Host "  2. Shut down, plug in the stick, and boot it from the one-time boot menu (UEFI mode)."
Write-Host "  3. The unlock runs before Windows on every cold boot. Repeat this step after each reboot."
