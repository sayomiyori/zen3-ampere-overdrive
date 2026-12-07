<div align="center">

<img src="assets/hero-banner.svg" alt="Zen3 x Ampere Overdrive — Полный гайд и телеметрия оптимизации Ryzen 5000 + RTX 3060 Ti + Windows 11" width="100%" />

<br />

<p>
  <a href="README.md">English</a> ·
  <strong>Русский</strong>
  &nbsp;&nbsp;|&nbsp;&nbsp;
  <a href="benchmarks/session-telemetry.json"><code>session-telemetry.json</code></a> ·
  <a href="docs/bios-zen3-ram-pbo2.md">BIOS &amp; Тайминги (EN)</a> ·
  <a href="docs/gpu-rtx30-ampere-tuning.md">GPU &amp; NVAPI (EN)</a> ·
  <a href="docs/windows11-kernel-latency.md">Ядро Win11 &amp; IRQ (EN)</a>
</p>

<p>
  <img src="assets/badges/cpu.svg" height="20" alt="CPU: Ryzen 5 5600 @ 4650 MHz All-Core" />&nbsp;
  <img src="assets/badges/ram.svg" height="20" alt="RAM: DDR4-3600 CL16 1:1 (300ns tRFC)" />&nbsp;
  <img src="assets/badges/gpu.svg" height="20" alt="GPU: RTX 3060 Ti 900mV | 8G ReBAR | DLSS 4 K" />
</p>
<p>
  <img src="assets/badges/whea.svg" height="20" alt="Stability: 0 WHEA Errors (APERF Verified)" />&nbsp;
  <img src="assets/badges/os.svg" height="20" alt="Win11 Kernel: IRQ Pinned | MMCSS 10 | ASPM Off" />&nbsp;
  <img src="assets/badges/dlss.svg" height="20" alt="Upscaling: DLSS 4 Preset K | x2 FrameGen" />
</p>

</div>

---

**Zen3 × Ampere Overdrive** — полная документация, шпаргалка BIOS, результаты инструментальных замеров (`До → После`) и набор PowerShell-скриптов с одно-кликовым откатом для рабочей и игровой станции **`AMD Ryzen 5 5600` + `ASRock B550M Steel Legend` + `16 GB DDR4-4133 SR` + `RTX 3060 Ti 8 GB` + `Windows 11 Pro`**.

Никакого форумного «змеиного масла» (`HPET`, `TcpAckFrequency`, отключения подкачки): каждое изменение проверено через аппаратные счётчики **`APERF/MPERF`**, **`ZenTimings`**, **`nvidia-smi`**, **`NVAPI DRS`** и журнал аппаратных ошибок **`WHEA-Logger` (`0` ошибок)**.

---

## Итоговая таблица показателей (`До → После`)

| Узел | Метрика | Было (Сток) | Стало (`Verified`) | Прирост / Эффект |
|---|---|---|---|---|
| **CPU (`Ryzen 5 5600`)** | Реальная эффективная частота `APERF/MPERF` под 100% 12-поточной нагрузкой | `~4175 MHz` (упор в лимит `PPT 76W`) | **`4650 MHz` одновременно по всем 12 потокам** | **+475 МГц (+11.4%) all-core**, `0` Clock Stretching (уровень 5600X) |
| **CPU (`PBO2 + CO`)** | Однопоточный буст и по-ядерный андервольт | `4450 MHz` сток | **`4650 MHz` + Per-Core CO** (`-18/-15/-24/-15/-25/-22`) | Точно по карте кремния `Event ID 55` (`145/150/137/150/133/141`), **`0` ошибок WHEA** |
| **ОЗУ и шина `FCLK`** | Частота `MCLK : FCLK : UCLK` | `2667 MT/s` (`FCLK 1333 MHz` JEDEC) | **`3600 MT/s` (`FCLK 1800 MHz`, `1:1:1`, `1T`)** | **+35% пропускной способности ОЗУ и шины Infinity Fabric** |
| **ОЗУ (Stage-1)** | Первичные тайминги, `tRC`, `tFAW`, `tRFC` | `19-19-19-43`, `tRC 83`, `tFAW 38`, `tRFC 630` (`350.7 ns`) | **`16-19-19-38`, `tRC 58`, `tRRDS/L/FAW 4/6/16`, `tRFC 540` (`300.57 ns`)** | Окно активации банков `tFAW` сжато на **58%**, рефреш на **14.3%** |
| **ОЗУ (Stage-2)** | Вторичные субтайминги | `SCL 5/5`, `tWTRS/L 5/14`, `tWR 26`, `tRTP 14` | **`SCL 4/4`, `tWTRS/L 4/12`, `tWR 16`, `tRTP 8`** | Перезарядка записи `tWR` ускорена на **38.5%** |
| **GPU (`RTX 3060 Ti`)** | `Resizable BAR` (`BAR1`) | `256 MiB` | **`8192 MiB` (весь буфер 8 ГБ)** | Прямой доступ CPU ко всей VRAM по `PCIe 4.0 x16` |
| **GPU (VF-кривая)** | Бинарная IEEE-754 кривая и шум в простое | Хвост выше `1.03V` лез до `1965 MHz`, кулеры залочены на `57%` | **Ровная полка `900 mV @ 1905.0 MHz` (`+1000` GDDR6), кулеры `0%` Zero-RPM** | Холоднее карта, ровный фреймтайм и полная тишина на рабочем столе |
| **GPU (`NVAPI DRS`)** | Профиль драйвера NVIDIA | `Force P2 = On` (`-200 MHz` VRAM), кэш `8 GB`, старый DLSS CNN | **`Force P2 = Off`, кэш шейдеров `10 GB`, глобальный `DLSS 4 Preset K`** | Память не сбрасывает частоту при RTX Video Super Resolution / Discord / Ollama |
| **Ядро Win11 (`IRQ`)** | Аппаратные прерывания (`ISR / DPC`) | Видеокарта + сеть + USB-мышь 1000 Гц толкались на `Core 0` | **GPU → `LP 6` (`Core 3`, Gold #2), Сеть → `LP 10` (`Core 5`)** | Разгружено `Core 0` под USB-мышь, срезаны пики `0.1% low` |
| **Планировщик и PCIe** | Таймер, `MMCSS`, `PCIe ASPM` | Изолированный таймер, `MMCSS=20` (`Medium`), `ASPM=0x1` | **`GlobalTimerResolutionRequests=1`, `MMCSS=10` (`High`), `ASPM=0x0`** | Минимально валидный резерв `mmcss.sys` + нет микросна шины PCIe |
| **Экраны и фон** | Герцовка мониторов и фоновые сервисы | Второй монитор на `60 Hz`; Wallpaper Engine и 6 служб в фоне | **Оба экрана `144 Hz` (`1440p` + `1080p`); Wallpaper `stop` + `pausevram`** | Убран рассинхрон `60/144 Hz` DWM и лишний расход ОЗУ/VRAM |
| **NVMe и Сеть** | Задержки файловой системы и сетевого стека | Запись `LastAccess` на каждый read; `Interrupt Moderation = On` | **`DisableLastAccess = 1`, исключения кэшей сборки, `Interrupt Moderation = Off`** | Быстрее мелкий I/O на NVMe и ниже джиттер пакетов в онлайне |

---

## Скриншоты `ZenTimings` (Stage 1 → Stage 2 Final)

<div align="center">
<table>
  <tr>
    <th align="center">Stage 1 (`3600 CL16 + tFAW 16 + tRFC 540`)</th>
    <th align="center">Stage 2 Final (`+ SCL 4/4, tWR 16, tRTP 8, tWTRS/L 4/12`)</th>
  </tr>
  <tr>
    <td align="center"><img src="assets/zentimings-stage1.png" alt="ZenTimings Stage 1" width="380" /></td>
    <td align="center"><img src="assets/zentimings-stage2-final.png" alt="ZenTimings Stage 2 Final" width="380" /></td>
  </tr>
</table>
</div>

---

## Полная шпаргалка BIOS (`ASRock B550M Steel Legend P3.90`) — на случай сброса BIOS

Вход в BIOS из админского PowerShell: `shutdown /r /fw /t 0` → `F6` (`Advanced Mode`).

### 1. Память (`OC Tweaker`)
- `DRAM Information` / `Load XMP Setting`: **`XMP 2.0 Profile 1`**, затем сразу ниже:
  - `DRAM Frequency`: **`DDR4-3600`**
  - `Infinity Fabric Frequency and Dividers`: **`1800 MHz`**
  - `DRAM Voltage`: **`1.350 V`**
- `OC Tweaker → DRAM Timing Configuration`:
  - `CAS# Latency (tCL)`: **`16`**
  - `RAS# to CAS# Read / Write (tRCDRD / tRCDWR)`: **`19`** / **`19`**
  - `Row Precharge Time (tRP)`: **`19`**
  - `RAS# Active Time (tRAS)`: **`38`**
  - `Row Cycle Time (tRC)`: **`58`**
  - `Trrds` / `Trrdl` / `Tfaw`: **`4`** / **`6`** / **`16`**
  - `Twtrs` / `Twtrl`: **`4`** / **`12`**
  - `Write Recovery Time (tWR)`: **`16`**
  - `TrdrdScL` / `TwrwrScL`: **`4`** / **`4`**
  - `Refresh Cycle Time (tRFC)`: **`540`**
  - `Read to Precharge (tRTP)`: **`8`**
  - `Gear Down Mode`: **`Enabled`**, `Command Rate`: **`1T`**, `Power Down Enable`: **`Disabled`**

### 2. Resizable BAR (`Boot` и `Advanced → PCI Configuration`)
- `Boot → CSM`: **`Disabled`**
- `Advanced → PCI Configuration → Above 4G Decoding`: **`Enabled`**
- `Advanced → PCI Configuration → C.A.M. (Clever Access Memory)`: **`Enabled`**

### 3. Процессор (`Advanced → AMD Overclocking → Accept → Precision Boost Overdrive`)
- `Precision Boost Overdrive`: **`Advanced`**
- `PBO Limits`: **`Manual`** → `PPT = 95 W`, `TDC = 60 A`, `EDC = 95 A` (под башню `ID-COOLING SE-224-XTS`)
- `PBO Scalar`: **`Auto`**
- `Max CPU Boost Clock Override`: **`Enabled (Positive)`** → **`200`** (`4650 MHz`)
- Подменю **`Curve Optimizer`** → **`Per Core`** (`Sign = Negative` на всех 6 ядрах):
  - `Core 0` *(CPPC 145)* → **`18`**
  - `Core 1` *(CPPC 150 ★ Gold #1)* → **`15`**
  - `Core 2` *(CPPC 137)* → **`24`**
  - `Core 3` *(CPPC 150 ★ Gold #2)* → **`15`**
  - `Core 4` *(CPPC 133)* → **`25`**
  - `Core 5` *(CPPC 141)* → **`22`**

> **Памятка по `WHEA Event ID 18`:** если когда-нибудь в лёгком простое случится внезапный ребут, посмотри в `Просмотр событий → Система → WHEA-Logger (Event 18)` поле **`Processor APIC ID`** (`0/1 → Core 0`, `2/3 → Core 1`, `4/5 → Core 2`, `6/7 → Core 3`, `8/9 → Core 4`, `10/11 → Core 5`) и уменьши `Negative` только у этого ядра на `3` пункта.

---

## Быстрый запуск скриптов (после переустановки Windows или чистого драйвера NVIDIA)

```powershell
# 1. Проверить эффективные частоты APERF/MPERF, карту ядер CPPC, ReBAR и ошибки WHEA:
powershell.exe -ExecutionPolicy Bypass -File .\scripts\01-verify-hardware-telemetry.ps1

# 2. Применить IRQ Affinity, PCIe ASPM Off, Timer/MMCSS и профиль NVAPI (Force P2 Off, 10GB Cache, DLSS 4 Preset K):
.\scripts\02-apply-os-irq-nvapi-admin.ps1

# 3. Выровнять бинарную VF-кривую MSI Afterburner (900 mV @ 1905.0 MHz + Zero-RPM авто-кулер):
.\scripts\04-patch-afterburner-vfcurve.ps1 -TargetCeilingMHz 1905.0

# 4. Ускорить дисковый I/O для разработки (disablelastaccess + исключения Defender + Low-Latency NIC):
.\scripts\05-boost-dev-io-admin.ps1

# 5. Полный откат твиков ОС и драйвера NVIDIA к заводским значениям:
.\scripts\03-rollback-os-irq-nvapi-admin.ps1
```

### Что останется сделать аппаратно вне софта
1. Подключить основной `2560×1440 @ 144 Hz` монитор кабелем **DisplayPort 1.4** вместо HDMI → в панели NVIDIA автоматически откроется **`G-SYNC Compatible`**.
2. Заменить 4-жильный патч-корд / переткнуть кабель в гигабитный порт роутера (сетевая `Realtek 2.5GbE` уже переведена в `Автосогласование`, текущий потолок `100 Mbps` — физический со стороны кабеля/роутера).
