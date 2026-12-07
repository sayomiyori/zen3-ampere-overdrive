#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Reverts all OS IRQ Affinity, Kernel Timer, MMCSS, and NVAPI Base Profile settings back to stock Windows/NVIDIA defaults.
#>
$ErrorActionPreference = 'Stop'

Write-Host "Reverting Interrupt Affinity, Kernel Timer, MMCSS, and NVAPI Base Profile to defaults..." -ForegroundColor Yellow

Get-PnpDevice -PresentOnly | Where-Object { $_.Class -in @('Display','Net') -and $_.InstanceId -match '^PCI\\' } | ForEach-Object {
    $affPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy"
    if (Test-Path $affPath) {
        Remove-ItemProperty -Path $affPath -Name "DevicePolicy" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $affPath -Name "AssignmentSetOverride" -ErrorAction SilentlyContinue
        Write-Host "  -> Cleared IRQ Affinity override on $($_.FriendlyName)"
    }
}

Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "GlobalTimerResolutionRequests" -ErrorAction SilentlyContinue
$mmcssBase = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
Set-ItemProperty -Path $mmcssBase -Name "SystemResponsiveness" -Type DWord -Value 20
$mmcssGames = "$mmcssBase\Tasks\Games"
Set-ItemProperty -Path $mmcssGames -Name "Priority" -Type DWord -Value 2
Set-ItemProperty -Path $mmcssGames -Name "Scheduling Category" -Type String -Value "Medium"
Set-ItemProperty -Path $mmcssGames -Name "SFIO Priority" -Type String -Value "Normal"

$nvpiExe = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Orbmu2k.nvidiaProfileInspector*" -Recurse -Filter "nvidiaProfileInspector.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($nvpiExe) {
    $asm = [Reflection.Assembly]::LoadFile($nvpiExe.FullName)
    $metaSvc = New-Object nvidiaProfileInspector.Common.DrsSettingsMetaService($null, $null)
    $decSvc  = New-Object nvidiaProfileInspector.Common.DrsDecrypterService($metaSvc)
    $setSvc  = New-Object nvidiaProfileInspector.Common.DrsSettingsService($metaSvc, $decSvc)
    $rm = $false
    foreach ($id in @(0x50166C5E, 0x00AC8497, 0x10E41E01, 0x10E41DF3)) {
        $setSvc.ResetValue("Base Profile", [uint32]$id, [ref]$rm)
    }
    Write-Host "  -> Reset NVAPI Base Profile overrides."
}

Write-Host "Rollback complete. Reboot Windows to apply." -ForegroundColor Green
