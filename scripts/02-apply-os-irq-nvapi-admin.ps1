#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Applies empirically verified Windows 11 & NVIDIA Ampere low-latency tweaks with automatic backup.
.PARAMETER GpuTargetLogicalProcessor
    Logical processor index for GPU ISR/DPC interrupts (default: 6 = Physical Core 3 primary thread on 6C/12T Zen 3).
.PARAMETER NicTargetLogicalProcessor
    Logical processor index for Ethernet NIC ISR/DPC interrupts (default: 10 = Physical Core 5 primary thread).
#>
param(
    [int]$GpuTargetLogicalProcessor = 6,
    [int]$NicTargetLogicalProcessor = 10,
    [string]$BackupDir = "$PSScriptRoot\..\backups"
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null

Write-Host "[1/5] Exporting Registry backups to $BackupDir ..." -ForegroundColor Cyan
& reg.exe export "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" "$BackupDir\kernel-before.reg" /y | Out-Null
& reg.exe export "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "$BackupDir\mmcss-before.reg" /y | Out-Null

Write-Host "[2/5] Disabling PCIe Link State Power Management (ASPM = Off on AC power)..." -ForegroundColor Cyan
& powercfg /setacvalueindex SCHEME_CURRENT SUB_PCIEXPRESS ASPM 0
& powercfg /setactive SCHEME_CURRENT

Write-Host "[3/5] Applying NVIDIA Base Profile via NVAPI DRS (Force P2 Off, 10GB Shader Cache, DLSS 4 Preset K)..." -ForegroundColor Cyan
$nvpiExe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Orbmu2k.nvidiaProfileInspector*" -Recurse -Filter "nvidiaProfileInspector.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($nvpiExe) {
    $asm = [Reflection.Assembly]::LoadFile($nvpiExe.FullName)
    $sr = New-Object System.IO.StreamReader($asm.GetManifestResourceStream("nvidiaProfileInspector.CustomSettingNames.xml"))
    $customNames = [nvidiaProfileInspector.Common.CustomSettings.CustomSettingNames]::FactoryLoadFromString($sr.ReadToEnd())
    $sr.Close()
    $refXmlPath = Join-Path (Split-Path $nvpiExe.FullName) "Reference.xml"
    $refNames = if (Test-Path $refXmlPath) { [nvidiaProfileInspector.Common.CustomSettings.CustomSettingNames]::FactoryLoadFromFile($refXmlPath) } else { $null }

    $metaSvc = New-Object nvidiaProfileInspector.Common.DrsSettingsMetaService($customNames, $refNames)
    $decSvc  = New-Object nvidiaProfileInspector.Common.DrsDecrypterService($metaSvc)
    $setSvc  = New-Object nvidiaProfileInspector.Common.DrsSettingsService($metaSvc, $decSvc)
    $scanSvc = New-Object nvidiaProfileInspector.Common.DrsScannerService($metaSvc, $decSvc)
    $impSvc  = New-Object nvidiaProfileInspector.Common.DrsImportService($metaSvc, $setSvc, $scanSvc, $decSvc)

    $impSvc.ExportProfiles((New-Object 'System.Collections.Generic.List[string]' (,[string[]]@("Base Profile"))), "$BackupDir\nvidia-base-profile-before.nip", $false)

    $setSvc.SetDwordValueToProfile("Base Profile", [uint32]0x50166C5E, [uint32]0x00000000) # CUDA - Force P2 State = Off
    $setSvc.SetDwordValueToProfile("Base Profile", [uint32]0x00AC8497, [uint32]0x00002800) # Shader Cache Size = 10 GB (10240 MB)
    $setSvc.SetDwordValueToProfile("Base Profile", [uint32]0x10E41E01, [uint32]0x00000001) # DLSS - Enable DLL Override = On
    $setSvc.SetDwordValueToProfile("Base Profile", [uint32]0x10E41DF3, [uint32]0x0000000B) # DLSS - Forced Preset Letter = Preset K (Transformer)
    Write-Host "  -> NVAPI Base Profile updated and backed up." -ForegroundColor Green
} else {
    Write-Warning "nvidiaProfileInspector not found in WinGet packages. Install via: winget install Orbmu2k.nvidiaProfileInspector"
}

Write-Host "[4/5] Pinning PCI Interrupt Affinity away from Core 0..." -ForegroundColor Cyan
$gpuDev = Get-PnpDevice -PresentOnly | Where-Object { $_.Class -eq 'Display' -and $_.FriendlyName -match 'NVIDIA' -and $_.InstanceId -match '^PCI\\' } | Select-Object -First 1
$nicDev = Get-PnpDevice -PresentOnly | Where-Object { $_.Class -eq 'Net' -and $_.InstanceId -match '^PCI\\' } | Select-Object -First 1

if ($gpuDev) {
    $gpuAffPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($gpuDev.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy"
    New-Item -Path $gpuAffPath -Force | Out-Null
    Set-ItemProperty -Path $gpuAffPath -Name "DevicePolicy" -Type DWord -Value 4
    Set-ItemProperty -Path $gpuAffPath -Name "AssignmentSetOverride" -Type Binary -Value ([BitConverter]::GetBytes([uint64](1L -shl $GpuTargetLogicalProcessor)))
    Write-Host "  -> $($gpuDev.FriendlyName) pinned to LP $GpuTargetLogicalProcessor" -ForegroundColor Green
}
if ($nicDev) {
    $nicAffPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($nicDev.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy"
    New-Item -Path $nicAffPath -Force | Out-Null
    Set-ItemProperty -Path $nicAffPath -Name "DevicePolicy" -Type DWord -Value 4
    Set-ItemProperty -Path $nicAffPath -Name "AssignmentSetOverride" -Type Binary -Value ([BitConverter]::GetBytes([uint64](1L -shl $NicTargetLogicalProcessor)))
    Write-Host "  -> $($nicDev.FriendlyName) pinned to LP $NicTargetLogicalProcessor" -ForegroundColor Green
}

Write-Host "[5/5] Setting Windows 11 GlobalTimerResolutionRequests=1 & MMCSS (SystemResponsiveness=10, Games=High)..." -ForegroundColor Cyan
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "GlobalTimerResolutionRequests" -Type DWord -Value 1
$mmcssBase = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
Set-ItemProperty -Path $mmcssBase -Name "SystemResponsiveness" -Type DWord -Value 10
$mmcssGames = "$mmcssBase\Tasks\Games"
Set-ItemProperty -Path $mmcssGames -Name "GPU Priority" -Type DWord -Value 8
Set-ItemProperty -Path $mmcssGames -Name "Priority" -Type DWord -Value 6
Set-ItemProperty -Path $mmcssGames -Name "Scheduling Category" -Type String -Value "High"
Set-ItemProperty -Path $mmcssGames -Name "SFIO Priority" -Type String -Value "High"

Write-Host "`nDone! Reboot Windows once to activate IRQ Affinity and GlobalTimerResolutionRequests." -ForegroundColor Green
