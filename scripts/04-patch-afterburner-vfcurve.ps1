#Requires -RunAsAdministrator
<#
.SYNOPSIS
    IEEE-754 binary VFCurve ceiling flattener & Auto-Fan restorer for MSI Afterburner RTX 30-series profiles.
.DESCRIPTION
    Many hand-dragged Afterburner undervolt curves leave high-voltage points (>1030 mV) stepping above the target
    frequency ceiling, causing voltage/clock spikes or instability, or leave FanMode=1 (locked constant fan RPM).
    This script cleanly closes Afterburner, backs up the profile .cfg, flattens every VFCurve point exceeding
    $TargetCeilingMHz to exact IEEE-754 float $TargetCeilingMHz, restores Zero-RPM Auto Fan control, and relaunches.
#>
param(
    [float]$TargetCeilingMHz = 1905.0,
    [string]$ProfilesDir = "${env:ProgramFiles(x86)}\MSI Afterburner\Profiles",
    [string[]]$Sections = @("[Startup]", "[Profile3]")
)
$ErrorActionPreference = 'Stop'

$abProc = Get-Process -Name "MSIAfterburner" -ErrorAction SilentlyContinue
if ($abProc) {
    Write-Host "Stopping MSI Afterburner cleanly before patching profile..." -ForegroundColor Cyan
    Stop-Process -InputObject $abProc -Force
    Start-Sleep -Seconds 1
}

$cfg = Get-ChildItem -Path $ProfilesDir -Filter "VEN_10DE*.cfg" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $cfg) { throw "No NVIDIA VEN_10DE*.cfg profile found in $ProfilesDir" }

Copy-Item $cfg.FullName "$($cfg.FullName).bak" -Force
Write-Host "Backed up $($cfg.Name) -> $($cfg.Name).bak" -ForegroundColor Green

$lines = Get-Content $cfg.FullName
$curSection = ""

for ($i = 0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i].Trim()
    if ($line -match '^\[.+\]$') {
        $curSection = $line
        continue
    }
    if ($curSection -notin $Sections) { continue }

    if ($line -match '^FanMode=1$') {
        $lines[$i] = "FanMode=0"
        Write-Host "  $curSection -> Restored FanMode=0 (Hardware Auto / Zero-RPM)" -ForegroundColor Green
    }
    elseif ($line -match '^VFCurve=([0-9A-Fa-f]+)$') {
        $hex = $Matches[1]
        $bytes = New-Object byte[] ($hex.Length / 2)
        for ($b = 0; $b -lt $bytes.Length; $b++) {
            $bytes[$b] = [Convert]::ToByte($hex.Substring($b * 2, 2), 16)
        }
        # Header = 12 bytes (version, flags, count), followed by 12-byte triplets (float mV, float MHz, float offset)
        $count = [BitConverter]::ToInt32($bytes, 8)
        $clamped = 0
        for ($pt = 0; $pt -lt $count; $pt++) {
            $freqOffset = 12 + ($pt * 12) + 4
            if ($freqOffset + 4 -le $bytes.Length) {
                $freq = [BitConverter]::ToSingle($bytes, $freqOffset)
                if ($freq -gt $TargetCeilingMHz) {
                    $newBytes = [BitConverter]::GetBytes([single]$TargetCeilingMHz)
                    [Array]::Copy($newBytes, 0, $bytes, $freqOffset, 4)
                    $clamped++
                }
            }
        }
        $newHex = ($bytes | ForEach-Object { $_.ToString("X2") }) -join ""
        $lines[$i] = "VFCurve=$newHex"
        Write-Host "  $curSection -> Flattened $clamped high-voltage points to exact $TargetCeilingMHz MHz" -ForegroundColor Green
    }
}

Set-Content -Path $cfg.FullName -Value $lines -Encoding ASCII
$abExe = Join-Path (Split-Path $ProfilesDir -Parent) "MSIAfterburner.exe"
if (Test-Path $abExe) {
    Start-Process -FilePath $abExe -ArgumentList "-Profile3"
    Write-Host "Relaunched MSI Afterburner with -Profile3." -ForegroundColor Green
}
