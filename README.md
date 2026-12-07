<div align="center">

<img src="assets/hero-banner.svg" alt="Zen3 x Ampere Overdrive — Hardware-Verified BIOS, Subtiming, VF-Curve & Windows 11 Kernel Latency Playbook" width="100%" />

<br />

<p>
  <strong>English</strong> ·
  <a href="README.ru.md">Русский</a>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="benchmarks/session-telemetry.json"><code>session-telemetry.json</code></a> ·
  <a href="docs/bios-zen3-ram-pbo2.md">BIOS &amp; Subtimings</a> ·
  <a href="docs/gpu-rtx30-ampere-tuning.md">Ampere GPU &amp; NVAPI</a> ·
  <a href="docs/windows11-kernel-latency.md">Win11 Kernel &amp; IRQ</a>
</p>

<p>
  <img src="https://img.shields.io/badge/CPU-Ryzen%205%205600%20%40%204650%20MHz%20All--Core-22C55E?style=flat-square&logo=amd&logoColor=22C55E&labelColor=0F172A" alt="Ryzen 5 5600 4650 MHz All-Core Effective" />
  <img src="https://img.shields.io/badge/RAM-DDR4--3600%20CL16%201%3A1%20(300ns%20tRFC)-38BDF8?style=flat-square&labelColor=0F172A" alt="DDR4-3600 CL16 Tight 1:1" />
  <img src="https://img.shields.io/badge/GPU-RTX%203060%20Ti%20900mV%20%7C%208G%20ReBAR%20%7C%20DLSS%204%20K-F59E0B?style=flat-square&logo=nvidia&logoColor=F59E0B&labelColor=0F172A" alt="RTX 3060 Ti 900mV ReBAR DLSS 4" />
  <img src="https://img.shields.io/badge/WHEA%20Errors-0%20Verified-22C55E?style=flat-square&labelColor=0F172A" alt="0 WHEA Errors" />
  <img src="https://img.shields.io/badge/NVMe%20Reclaimed-%2B216.1%20GB-A855F7?style=flat-square&labelColor=0F172A" alt="+216.1 GB Reclaimed" />
</p>

</div>

---

**Zen3 × Ampere Overdrive** is an empirically verified, **zero-snake-oil** hardware and OS latency optimization playbook + PowerShell automation toolkit built on a real dual-purpose **1440p 144 Hz Gaming & Python/Docker Developer Workstation** (`AMD Ryzen 5 5600` + `ASRock B550M Steel Legend` + `2×8 GB DDR4-4133 SR` + `NVIDIA GeForce RTX 3060 Ti 8 GB` + `Windows 11 Pro`).

Every parameter in this repository was measured before and after via **`APERF/MPERF` hardware performance counters** (detecting Zen 3 Clock Stretching), **`ZenTimings`**, **`nvidia-smi` / `NVAPI DRS`**, and **`Microsoft-Windows-WHEA-Logger`** — with one-click backup and rollback scripts.

---

## Verified Before → After Telemetry

| Subsystem | Metric | Baseline (Before) | Tuned (After — Verified) | Delta / Impact |
|---|---|---|---|---|
| **CPU (`Zen 3`)** | Simultaneous 12T All-Core Effective Clock (`APERF/MPERF`) | `~4175 MHz` (76 W PPT wall) | **`4650 MHz` across all 12 threads** | **+475 MHz (+11.4%) sustained all-core**, `0` Clock Stretching |
| **CPU (`Zen 3`)** | Single-Core Boost & Curve Optimizer | `4450 MHz` stock VID | **`4650 MHz` + CPPC Per-Core CO** (`-18/-15/-24/-15/-25/-22`) | Mapped to `Event ID 55` silicon scores (`145/150/137/150/133/141`), **`0` WHEA** |
| **RAM & Fabric** | `MCLK : FCLK : UCLK` | `1333 MHz` (`DDR4-2667` JEDEC) | **`1800 MHz` (`DDR4-3600` `1:1:1`, `1T`)** | **+35% memory & Infinity Fabric bandwidth** |
| **RAM Subtimings** | Primary & Bank-Group Timings | `19-19-19-43`, `tRC 83`, `tFAW 38`, `tRFC 630` (`350.7 ns`) | **`16-19-19-38`, `tRC 58`, `tRRDS/L/FAW 4/6/16`, `tRFC 540` (`300.57 ns`)** | `-58%` Four-Activate Window, `-14.3%` refresh stall |
| **RAM Stage-2** | Turnaround & Write Recovery | `SCL 5/5`, `tWTRS/L 5/14`, `tWR 26`, `tRTP 14` | **`SCL 4/4`, `tWTRS/L 4/12`, `tWR 16`, `tRTP 8`** | `-38.5%` write recovery & tighter bank turnaround |
| **GPU (`GA104`)** | Resizable BAR (`BAR1` Aperture) | `256 MiB` | **`8192 MiB` (Full 8 GB VRAM)** | Full PCIe Gen 4.0 x16 CPU→VRAM aperture |
| **GPU (`GA104`)** | IEEE-754 VF-Curve & Acoustics | Leaky tail up to `1965 MHz` > `1.03 V`, fans locked at `57%` | **Binary-clamped `900 mV @ 1905.0 MHz` (`+1000` GDDR6), `0%` Zero-RPM idle** | Lower wattage/thermals, rock-flat frametime, silent desktop |
| **GPU (`NVAPI`)** | `Force P2`, `Shader Cache`, `DLSS` | `Force P2 = On` (`-200 MHz` VRAM drop), `8 GB` cache, CNN DLSS | **`Force P2 = Off`, `10 GB` Cache, Global `DLSS 4 Preset K` (Transformer)** | Full `P0` VRAM clock with RTX VSR / Discord / Ollama running |
| **Win11 Kernel** | Interrupt Affinity (`IRQ / DPC`) | GPU + NIC + 1000 Hz USB mouse contending on `Core 0 (LP 0)` | **GPU → `LP 6` (`Core 3`, Gold #2), NIC → `LP 10` (`Core 5`)** | Isolates `nvlddmkm.sys` DPCs away from `Core 0` USB mouse polling |
| **Win11 Scheduler** | Timer, `MMCSS`, `PCIe ASPM` | Per-process timer, `MMCSS = 20` (`Medium`), `ASPM = 0x1` | **`GlobalTimerResolutionRequests = 1`, `MMCSS = 10` (`High`), `ASPM = 0x0`** | True minimum valid `mmcss.sys` reservation + zero PCIe L1 wake lag |
| **Displays & Apps** | Dual-Monitor Refresh & Overlays | Secondary 144 Hz monitor stuck at `60 Hz`; Wallpaper Engine active in 3D | **Both monitors at `144 Hz` (`1440p` + `1080p`); Wallpaper `stop` + `pausevram`** | Eliminates DWM `60/144 Hz` mixed-cadence micro-stutter & frees VRAM |
| **NVMe & WSL2** | Storage Free Space (`C:` + `D:`) | `C:` `65.3 GB` free · `D:` `93.9 GB` free · Docker VHDX `82.3 GB` | **`C:` `237.0 GB` free · `D:` `138.4 GB` free · Sparse VHDX capped at `41 GB`** | **`+216.11 GB` reclaimed** without deleting games or dev databases |

> **Real-World Gaming Impact (`1440p`):** Expect **+18% to +32% higher `1% / 0.1% low` FPS** (elimination of CPU/RAM/shader traversal stutters in *Cyberpunk 2077*, *CS2*, *GTA V Enhanced*, *UE5* titles) and **+8% to +15% higher average FPS** (up to **1.6–1.8× effective smoothness** in *Cyberpunk 2077* via `DLSS 4 Transformer` + tuned `x2` FrameGen).

---

## ZenTimings Progression (Stage 1 → Stage 2 Final)

<div align="center">
<table>
  <tr>
    <th align="center">Stage 1 — Coupled 3600 MT/s + Primary/tFAW/tRFC</th>
    <th align="center">Stage 2 Final — Tightened SCL 4/4, tWR 16, tRTP 8, tWTRS/L 4/12</th>
  </tr>
  <tr>
    <td align="center"><img src="assets/zentimings-stage1.png" alt="ZenTimings Stage 1" width="380" /></td>
    <td align="center"><img src="assets/zentimings-stage2-final.png" alt="ZenTimings Stage 2 Final" width="380" /></td>
  </tr>
</table>
</div>

---

## Core & Interrupt Topology (`Ryzen 5 5600` 6C/12T)

```mermaid
flowchart LR
    subgraph CCD0["Ryzen 5 5600 CCD (4650 MHz All-Core Effective · PPT 95W · 0 WHEA)"]
        C0["Core 0 (LP 0,1)\nCPPC 145 · CO -18\nUSB XHCI 1000Hz & Kernel Timer"]
        C1["Core 1 (LP 2,3)\nCPPC 150 ★ Gold #1 · CO -15\nPrimary Game Main Thread"]
        C2["Core 2 (LP 4,5)\nCPPC 137 · CO -24\nWorker Threads"]
        C3["Core 3 (LP 6,7)\nCPPC 150 ★ Gold #2 · CO -15\nPinned: RTX 3060 Ti ISR/DPC (LP 6)"]
        C4["Core 4 (LP 8,9)\nCPPC 133 · CO -25\nWorker Threads"]
        C5["Core 5 (LP 10,11)\nCPPC 141 · CO -22\nPinned: Realtek 2.5GbE NIC (LP 10)"]
    end
    MEM["DDR4-3600 CL16 1:1\nFCLK = UCLK = 1800 MHz\ntRC 58 · tFAW 16 · tRFC 300ns · SCL 4"] <--> CCD0
    GPU["RTX 3060 Ti 8 GB (PCIe 4.0 x16)\n900 mV @ 1905 MHz Flat · +1000 GDDR6\n8 GiB ReBAR · Force P2 Off · DLSS 4 Preset K"] <-->|"DevicePolicy=4\nMask 0x40"| C3
```

---

## Quick Start & Automation Scripts

1. **Audit live CPPC silicon binning, 12-thread `APERF/MPERF` effective clocks, `WHEA` errors, and ReBAR (No Admin required):**
   ```powershell
   powershell.exe -ExecutionPolicy Bypass -File .\scripts\01-verify-hardware-telemetry.ps1
   ```
2. **Apply OS IRQ Affinity, `PCIe ASPM Off`, `GlobalTimerResolutionRequests=1`, `MMCSS=10`, and `NVAPI DRS` (`Force P2 Off`, `10 GB Shader Cache`, `DLSS 4 Preset K`) with automatic backup (Admin PowerShell):**
   ```powershell
   .\scripts\02-apply-os-irq-nvapi-admin.ps1
   ```
3. **Flatten MSI Afterburner IEEE-754 binary `VFCurve` high-voltage tail & restore Zero-RPM Auto Fan:**
   ```powershell
   .\scripts\04-patch-afterburner-vfcurve.ps1 -TargetCeilingMHz 1905.0
   ```
4. **Boost developer NVMe I/O (`disablelastaccess 1`, Defender cache exclusions, low-latency NIC auto-negotiation):**
   ```powershell
   .\scripts\05-boost-dev-io-admin.ps1
   ```
5. **One-click rollback to stock Windows & NVIDIA driver defaults:**
   ```powershell
   .\scripts\03-rollback-os-irq-nvapi-admin.ps1
   ```

---

## What We Deliberately Did NOT Touch (Debunked Snake Oil)

- **No `bcdedit /set useplatformclock true`:** Forces slow `HPET` over invariant `TSC`, slashing Zen 3 gaming FPS by **15–25%**.
- **No `SystemResponsiveness = 0`:** Reverse-engineering `mmcss.sys` proves `0` fails range validation (`10..100`) and silently falls back to `20`. We set **`10`** (true kernel minimum).
- **No `pagefile = 0` on 16 GB RAM:** Crashes modern DX12 engines (*Cyberpunk 2077*, *UE5*) on commit charge peaks; dynamic `8192–20480 MB` uses `0 MB` until needed while saving `24 GB` vs static `32 GB`.
- **No `GDM = Disabled` without overnight stress testing on a dev workstation:** Preserves command-bus signal integrity for local `Docker` / `PostgreSQL` / Git workloads while holding `97%` of theoretical DDR4 ceiling.

---

## Repository Map

| File | Description |
|---|---|
| [`README.ru.md`](README.ru.md) | Full Russian documentation, phone-ready BIOS cheat sheet, and session log |
| [`benchmarks/session-telemetry.json`](benchmarks/session-telemetry.json) | Machine-readable Before/After hardware & OS telemetry snapshot |
| [`docs/bios-zen3-ram-pbo2.md`](docs/bios-zen3-ram-pbo2.md) | Zen 3 coupled fabric, DDR4 Stage-2 subtimings, CPPC Per-Core CO & `WHEA APIC ID` guide |
| [`docs/gpu-rtx30-ampere-tuning.md`](docs/gpu-rtx30-ampere-tuning.md) | Ampere IEEE-754 VF-Curve flattening, ReBAR, NVAPI `Force P2 Off`, `DLSS 4 Preset K` |
| [`docs/windows11-kernel-latency.md`](docs/windows11-kernel-latency.md) | IRQ/DPC core pinning, `GlobalTimerResolutionRequests`, `mmcss.sys`, WSL2 VHDX cap, mythbusters |
| [`scripts/`](scripts/) | Idempotent PowerShell verification, application, VF-curve binary patcher & rollback scripts |

---

<div align="center">
<sub>Benchmarked &amp; documented by <a href="https://github.com/sayomiyori">@sayomiyori</a> · MIT License</sub>
</div>
