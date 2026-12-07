# Windows 11 Kernel Latency, IRQ Pinning, Storage & Anti-Snake-Oil Guide

Every OS-level change in this repository is grounded in Microsoft Windows kernel documentation, `mmcss.sys` disassembly, and empirical telemetry (`PresentMon`, `xperf` DPC/ISR, `APERF/MPERF`) from community research hubs (`BoringBoredom/PC-Optimization-Hub`, `amitxv/PC-Tuning`, `valleyofdoom/AutoGpuAffinity`).

---

## 1. CPU Power Plan & PCIe ASPM

- **Windows Power Scheme:** **`Balanced` (`381b4222-f694-41f0-9685-ff5bb260df2e`)**.
  - *Why not "Ultimate Performance"?* On Zen 3 with `AGESA 1.2.0.F`, `Ultimate Performance` blocks `C6` core sleep states across idle cores, stealing package thermal/electrical headroom (`PPT/EDC`) from active single-thread boost cores. `Balanced` allows Windows 11 to read AMD `CPPC` preferred-core tags (`Core 1` and `Core 3`) while sleeping unused cores.
- **PCIe Link State Power Management (`ASPM`):** **`0x0` (`Off` on AC power)**.
  - *Why:* Switching to `Balanced` defaults `SUB_PCIEXPRESS ASPM` to `0x1` (`Moderate power savings`), allowing PCIe 4.0 GPU and NVMe links to enter `L0s/L1` micro-sleep and adding wake latency spikes during asset streaming.

---

## 2. Hardware Interrupt Affinity (`IRQ / DPC Pinning`)

By default (`DevicePolicy = 0`), Windows routes ISR and DPC queues for `nvlddmkm.sys` (NVIDIA GPU), `ndis.sys` (Ethernet NIC), and `USBXHCI.SYS` (1000+ Hz gaming mouse polling) onto **`Core 0` (`LP 0`)**. Under heavy GPU + mouse load, `nvlddmkm.sys` DPC execution delays mouse packet processing on `LP 0`.

Using standard Windows `Interrupt Management\Affinity Policy` (`DevicePolicy = 4 / IrqPolicySpecifiedProcessors` + 8-byte little-endian `KAFFINITY` mask):
- **`RTX 3060 Ti`** → pinned strictly to **`LP 6`** (`Mask = 40 00 00 00 00 00 00 00`), the primary physical thread of **`Core 3`** (our second `CPPC 150` Gold core). Pinning a single thread rather than both SMT siblings (`LP 6 + LP 7`) prevents DPC cache bouncing across SMT threads.
- **`Realtek 2.5GbE NIC`** → pinned to **`LP 10`** (`Mask = 00 04 00 00 00 00 00 00`, physical **`Core 5`**), with `*InterruptModeration = 0` (`Disabled`) and `*SpeedDuplex = 0` (`Auto-Negotiation`).
- **`Core 0` (`LP 0`)** → left clean for Windows kernel timer and USB XHCI mouse/keyboard interrupts.

---

## 3. Windows 11 Timer Resolution & `MMCSS`

1. **`GlobalTimerResolutionRequests = 1`** (`HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel`):
   - In Windows 11, Microsoft changed `timeBeginPeriod()` so timer resolution requests (`0.5 ms` / `1.0 ms`) only affect the owning process and break when windows lose focus/occlusion rules trigger. Setting `GlobalTimerResolutionRequests = 1` restores deterministic global scheduler tick granularity documented by Microsoft.
2. **`MMCSS` (`Multimedia Class Scheduler Service`):**
   - `SystemResponsiveness = 10` (`0xA`). **Critical note from `mmcss.sys` binary disassembly:** thousands of internet guides tell users to set `SystemResponsiveness = 0`. In `mmcss.sys`, `0` fails range validation (`10..100`) and silently falls back to `20` (reserving 20% CPU for low-priority background work). **`10` is the true minimum valid kernel value.**
   - `Tasks\Games`: `GPU Priority = 8`, `Priority = 6`, `Scheduling Category = High`, `SFIO Priority = High`.

---

## 4. NVMe Filesystem & Network Low-Latency I/O

| Optimization | Configuration | Performance Rationale |
|---|---|---|
| **NTFS Metadata Overhead** | `fsutil behavior set disablelastaccess 1` | Stops redundant NTFS timestamp writes on every small-file read (`git status`, shader loading, Python/Node package imports). |
| **Defender Build/Cache Exclusions** | Exclude local package caches (`uv`, `pip`) & dev workspaces | Eliminates synchronous `MsMpEng.exe` minifilter scan stalls during local builds and test runs. |
| **Dynamic Virtual Commit (`pagefile.sys`)** | `8192–20480 MB` dynamic (`CurrentUsage = 0 MB`) | Keeps active gameplay 100% in physical `DDR4-3600` RAM while preventing DX12 virtual commit-charge crashes. |
| **NIC Low-Latency Interrupts** | `*InterruptModeration = 0` (`Disabled`), `*SpeedDuplex = 0` (`Auto`) | Delivers incoming UDP game packets immediately instead of coalescing frames in NIC hardware buffers. |

---

## 5. Anti-Snake-Oil Table (Popular Forum Tweaks We Deliberately Avoided)

| Myth / Tweak | Why It Hurts Performance (Verified) |
|---|---|
| `bcdedit /set useplatformclock true` | Forces slow legacy `HPET` as primary OS timer instead of invariant `TSC`, **destroying Zen 3 gaming FPS by 15–25%**. |
| `SystemResponsiveness = 0` | Invalid in `mmcss.sys` range check (`10..100`) — silently reverts to stock `20`. Use `10`. |
| Disabling `pagefile.sys` on 16 GB RAM | Causes immediate `Out of Memory` crashes in DX12 titles (`Cyberpunk 2077`, `UE5`) that demand committed virtual address space even when physical RAM is free. |
| Disabling `Fullscreen Optimizations (FSO)` | Breaks Windows 11 `Independent Flip` (`SwapEffectUpgradeEnable=1`) and `AutoHDR`, increasing borderless latency. |
| `TcpAckFrequency = 1` | Disables delayed ACK coalescing from the Windows XP era, hurting high-bandwidth TCP downloads (`Steam`, `docker pull`) for zero modern UDP game benefit. |
| Blind `-30 All-Core` Curve Optimizer | Crashes `CPPC 150` Gold Preferred Cores at light desktop idle (`WHEA Event 18`) because they already run minimal factory VID. |
