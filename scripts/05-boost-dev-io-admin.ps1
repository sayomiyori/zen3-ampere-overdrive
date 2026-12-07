#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Developer Workstation I/O & Low-Latency NIC Optimization.
.DESCRIPTION
    1. Disables NTFS LastAccess timestamp writes (`fsutil behavior set disablelastaccess 1`) to cut small-file metadata overhead.
    2. Adds configurable Microsoft Defender exclusions for developer workspaces and Python/Docker caches.
    3. Switches Realtek 2.5GbE NIC to Auto-Negotiation (`*SpeedDuplex = 0`) and disables `*InterruptModeration` for lower ping jitter.
#>
param(
    [string[]]$DevWorkspacePaths = @(
        "$env:LOCALAPPDATA\uv",
        "$env:LOCALAPPDATA\pip"
    )
)
$ErrorActionPreference = 'Stop'

Write-Host "[1/3] Disabling NTFS LastAccess updates..." -ForegroundColor Cyan
& fsutil.exe behavior set disablelastaccess 1

Write-Host "[2/3] Configuring Microsoft Defender exclusions for package caches / dev paths..." -ForegroundColor Cyan
foreach ($p in $DevWorkspacePaths) {
    if (Test-Path $p) {
        Add-MpPreference -ExclusionPath $p -ErrorAction SilentlyContinue
        Write-Host "  -> Added Defender exclusion: $p" -ForegroundColor Green
    }
}

Write-Host "[3/3] Tuning Ethernet NIC (Auto-Negotiation + Interrupt Moderation Disabled)..." -ForegroundColor Cyan
$nic = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1
if ($nic) {
    Set-NetAdapterAdvancedProperty -Name $nic.Name -RegistryKeyword "*SpeedDuplex" -RegistryValue 0 -NoRestart -ErrorAction SilentlyContinue
    Set-NetAdapterAdvancedProperty -Name $nic.Name -RegistryKeyword "*InterruptModeration" -RegistryValue 0 -NoRestart -ErrorAction SilentlyContinue
    Restart-NetAdapter -Name $nic.Name
    Start-Sleep -Seconds 4
    $updated = Get-NetAdapter -Name $nic.Name
    Write-Host "  -> $($updated.InterfaceDescription): Status=$($updated.Status) | LinkSpeed=$($updated.LinkSpeed)" -ForegroundColor Green
}
