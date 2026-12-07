# NVIDIA Ampere (`RTX 3060 Ti` GA104) Tuning: VF-Curve, ReBAR, NVAPI DRS & DLSS 4

Reference GPU: **Gigabyte GeForce RTX 3060 Ti 8 GB GDDR6** (`GA104`, `PCIe 4.0 x16`, Driver `621.24`)

---

## 1. Resizable BAR (`256 MiB → 8192 MiB`)

Stock BIOS settings (`CSM = Enabled` or `C.A.M. = Disabled`) restrict CPU PCIe aperture access to a sliding `256 MiB` window (`BAR1 Memory Usage Total: 256 MiB`).
- **BIOS Path (`ASRock B550M`):**
  1. `Boot → CSM (Compatibility Support Module)` → **`Disabled`** (requires GPT UEFI boot disk).
  2. `Advanced → PCI Configuration → Above 4G Decoding` → **`Enabled`**.
  3. `Advanced → PCI Configuration → C.A.M. (Clever Access Memory)` → **`Enabled`**.
- **Verification:** `nvidia-smi -q -d MEMORY` → `BAR1 Memory Usage Total : 8192 MiB`.

---

## 2. IEEE-754 Binary VF-Curve Flattening (`900 mV @ 1905.0 MHz`) & Zero-RPM Fan Restore

Ampere `GA104` hits strict board power limits (`200–220 W`) around `1.05–1.08 V`, causing boost clocks to bounce erratically between `1860 MHz` and `1980 MHz` as temperatures climb.

When hand-editing MSI Afterburner's `Ctrl+F` curve, two hidden bugs frequently occur in `VEN_10DE*.cfg`:
1. **Leaky high-voltage tail:** Points above `1031 mV` (indices `93..126` in the serialized IEEE-754 float triplet array) remain slightly higher than the `900 mV` shelf (e.g. `1920..1965 MHz`), allowing transient voltage jumps past `1.03 V`.
2. **Locked manual fan flag (`FanMode=1`):** Leaves fans spinning at a constant `57%` at `43 °C` desktop idle instead of hardware `Zero-RPM` (`0%`).

`scripts/04-patch-afterburner-vfcurve.ps1` parses the raw hexadecimal IEEE-754 `VFCurve` buffer directly, clamps every point exceeding `1905.0 MHz` to exact `0x44EE2000` (`1905.0f`), sets `FanMode=0`, and preserves `+1000 MHz` GDDR6 memory offset (`14.0 → 16.0 Gbps`, `512 GB/s` effective bandwidth).

---

## 3. Hidden Ampere Driver Overrides via `NVAPI DRS` (`nvidiaProfileInspector`)

Applied automatically via `scripts/02-apply-os-irq-nvapi-admin.ps1`:

| NVAPI Setting Name | Hex Setting ID | Stock Value | Tuned Value | Why It Matters on RTX 30-Series |
|---|---:|---|---|---|
| `CUDA - Force P2 State` | `0x50166C5E` | `0x1` (`On`) | **`0x0` (`Off`)** | On Ampere, **any** background CUDA/NVENC workload — including **RTX Video Super Resolution** in a browser on monitor #2, Discord stream encoding, OBS, or local `Ollama` — forces VRAM into `P2` state (`-200 MHz` memory clock penalty during gameplay). Disabling `Force P2` preserves full `P0` memory bandwidth. |
| `Shader Cache - Cache Size` | `0x00AC8497` | `4 GB / 8 GB` | **`0x2800` (`10 GB`)** | Prevents FIFO shader cache eviction and traversal recompilation stutters across multiple modern DX12/UE5 titles. |
| `DLSS - Enable DLL Override` | `0x10E41E01` | `0x0` (`Off`) | **`0x1` (`On`)** | Substitutes the latest driver-bundled NGX DLSS Super Resolution runtime globally without per-game DLL tampering. |
| `DLSS - Forced Preset Letter` | `0x10E41DF3` | `0x0` (`Default`) | **`0xB` (`Preset K`)** | Forces **DLSS 4 Transformer** globally across DLSS 2/3 titles, dramatically cutting ghosting and improving fine-detail stability at 1440p Quality/Balanced. |

> **Dual 144 Hz Monitor Idle Note:** Running `2560×1440 @ 144 Hz` + `1920×1080 @ 144 Hz` simultaneously exceeds `GA104`'s single-head pixel clock blanking interval, keeping GDDR6 in `P3` (`5001 MHz`, `~40.5 W`, `45 °C` passive at `0%` fan). This is normal hardware scanout behavior and prevents screen flicker.

---

## 4. Cyberpunk 2077 (`1440p` RTX 3060 Ti Profile)

- **`UserSettings.json`:**
  - `DLSS_BackendPreset`: `"Transformer"` (`index: 0`), `DLSS_NewSharpness`: `0.25` (Transformer produces native edge contrast; `1.0` causes ringing artifacts).
- **Ampere Frame Generation (`dlssg_sm86.ini`):**
  - `MaxGeneratedFrames = 1` (**`x2` mode** — `x3`/`x4` on 8 GB VRAM adds disproportionate input latency and optical-flow disocclusion artifacts without G-Sync VRR).
  - `Optimized = 1` (reduces compute overhead on `GA104` async queues).
  - `Logging Level = 0` (eliminates per-frame disk I/O logging overhead).
