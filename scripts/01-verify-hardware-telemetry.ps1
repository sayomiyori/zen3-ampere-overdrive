<#
.SYNOPSIS
    Zen3 x Ampere Overdrive — Live Hardware & Kernel Telemetry Verifier (Read-Only).
.DESCRIPTION
    Verifies:
      1. Event ID 55 CPPC silicon ranking across all physical CPU cores.
      2. Native 12-thread C# FPU APERF/MPERF true effective clock (detects Clock Stretching).
      3. Microsoft-Windows-WHEA-Logger error count since last boot (including post-burst transient).
      4. NVIDIA Resizable BAR (BAR1 MiB), P-state, idle wattage, and Zero-RPM fan state.
      5. Windows 11 GlobalTimerResolutionRequests, MMCSS, PCIe ASPM, and PCI MSI/IRQ Affinity masks.
#>
$ErrorActionPreference = 'Stop'

Write-Host "=== [1/5] CPPC Silicon Ranking (Kernel-Processor-Power Event ID 55) ===" -ForegroundColor Cyan
$ev55 = Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Processor-Power'; Id=55} -MaxEvents 24 -ErrorAction SilentlyContinue
if ($ev55) {
    $seen = @{}
    foreach ($e in $ev55) {
        $xml = [xml]$e.ToXml()
        $d = @{}
        foreach ($node in $xml.Event.EventData.Data) { $d[$node.Name] = $node.'#text' }
        $key = "$($d.Group):$($d.Number)"
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = [PSCustomObject]@{
                LP              = [int]$d.Number
                PhysicalCore    = [math]::Floor([int]$d.Number / 2)
                HighestPerfCPPC = [int]$d.HighestPerformance
            }
        }
    }
    $seen.Values | Sort-Object LP | Format-Table -AutoSize
}

Write-Host "=== [2/5] Native Multi-Thread APERF/MPERF Effective Clock & WHEA Check ===" -ForegroundColor Cyan
$code = @"
using System;
using System.Diagnostics;
using System.Threading.Tasks;
public static class ZenEffectiveBench {
    public static Task StartBurn(int ms) {
        return Task.Run(() => {
            Parallel.For(0, Environment.ProcessorCount, i => {
                var sw = Stopwatch.StartNew();
                double x = 1.0001 + i;
                while (sw.ElapsedMilliseconds < ms) {
                    for (int k = 0; k < 50000; k++) x = Math.Sqrt(x * 1.000001 + 0.999999);
                }
                GC.KeepAlive(x);
            });
        });
    }
}
"@
if (-not ("ZenEffectiveBench" -as [type])) { Add-Type -TypeDefinition $code }

$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$baseMhz = [double]$cpu.MaxClockSpeed
$boot = $os.LastBootUpTime

$t = [ZenEffectiveBench]::StartBurn(2200)
Start-Sleep -Milliseconds 400
$samples = Get-Counter '\Processor Information(0,*)\% Processor Performance' -SampleInterval 1 -MaxSamples 1
$t.Wait()
Start-Sleep -Milliseconds 400

$wheaCount = @(Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WHEA-Logger'; StartTime=$boot} -ErrorAction SilentlyContinue).Count
$lps = $samples.CounterSamples | Where-Object { $_.InstanceName -notmatch '_Total' } | Sort-Object { [int]($_.InstanceName.Split(',')[1]) }
$avgMhz = [math]::Round($baseMhz * (($lps | Measure-Object -Property CookedValue -Average).Average) / 100.0, 0)

Write-Host "Base Clock: $baseMhz MHz | Simultaneous All-Core Effective Avg: $avgMhz MHz | WHEA Errors Since Boot: $wheaCount" -ForegroundColor Green
($lps | ForEach-Object { "$($_.InstanceName)=$([math]::Round($baseMhz * $_.CookedValue / 100.0, 0)) MHz" }) -join " | "

Write-Host "`n=== [3/5] NVIDIA GPU State & Resizable BAR ===" -ForegroundColor Cyan
& nvidia-smi --query-gpu=name,driver_version,pcie.link.gen.current,pcie.link.width.current,clocks.gr,clocks.mem,power.draw,temperature.gpu,fan.speed,pstate --format=csv
& nvidia-smi -q -d MEMORY | Select-String "BAR1 Memory Usage" -Context 0,3

Write-Host "`n=== [4/5] Kernel Timer, MMCSS & PCIe ASPM ===" -ForegroundColor Cyan
$kern = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -ErrorAction SilentlyContinue
$mmcss = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -ErrorAction SilentlyContinue
$games = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" -ErrorAction SilentlyContinue
Write-Host "GlobalTimerResolutionRequests = $($kern.GlobalTimerResolutionRequests)"
Write-Host "MMCSS SystemResponsiveness = $($mmcss.SystemResponsiveness) | Games Priority = $($games.Priority) | Scheduling = $($games.'Scheduling Category') | SFIO = $($games.'SFIO Priority')"
& powercfg /qh SCHEME_CURRENT SUB_PCIEXPRESS ASPM | Select-String "Current AC|Текущий индекс"

Write-Host "`n=== [5/5] PCI MSI & Interrupt Affinity Policy ===" -ForegroundColor Cyan
Get-PnpDevice -PresentOnly | Where-Object { $_.Class -in @('Display','Net','SCSIAdapter') -and $_.InstanceId -match '^PCI\\' } | ForEach-Object {
    $msiPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
    $affPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($_.InstanceId)\Device Parameters\Interrupt Management\Affinity Policy"
    $msi = (Get-ItemProperty $msiPath -ErrorAction SilentlyContinue).MSISupported
    $aff = Get-ItemProperty $affPath -ErrorAction SilentlyContinue
    $maskHex = if ($aff.AssignmentSetOverride) { ($aff.AssignmentSetOverride | ForEach-Object { "{0:X2}" -f $_ }) -join " " } else { "Default" }
    Write-Host "$($_.Class) | $($_.FriendlyName) | MSI=$msi | Policy=$($aff.DevicePolicy) | Mask=[$maskHex]"
}
