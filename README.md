![OpenPhone Legacy Patcher](docs/screenshots/social-preview.png)

# OpenPhone Legacy Patcher

**OpenPhone Legacy Patcher** is an open-source macOS utility (macOS 10.15 Catalina through macOS 15, Intel `x86_64` and Apple Silicon `arm64`) for installing, tethered-booting, and live-patching **iOS 18.7.12** (`22H390`) on **iPhone 7** and **iPhone 7 Plus** (`A10 / T8010`). It ships as a standalone Universal macOS installer (`.dmg` and `.pkg`) and full command-line toolkit with built-in thermal, call audio, Qualcomm SMS, and USB-C DFU fixes.

- **Latest Release:** [Download OpenPhone Legacy Patcher v1.0.1 (DMG & PKG)](https://github.com/Alisina7/OpenPhone-Legacy-Patcher/releases/latest)
- **Languages:** English, فارسی (Persian, RTL), العربية (Arabic, RTL), Deutsch, Español, Türkçe, 简体中文
- **License:** [MIT](LICENSE) | **Machine-Readable Index:** [llms.txt](llms.txt) | **Changelog:** [CHANGELOG.md](CHANGELOG.md)

---

## Download & Install

Choose either prebuilt Universal 2 installer from the [GitHub Releases](https://github.com/Alisina7/OpenPhone-Legacy-Patcher/releases/latest) page:

| Package | Best For | Architecture & OS |
|---------|----------|-------------------|
| `OpenPhone-Legacy-Patcher-1.0.1-macOS-Universal.dmg` | Drag-and-drop into `/Applications` | Universal (`x86_64` macOS 10.15+, `arm64` macOS 11.0+) |
| `OpenPhone-Legacy-Patcher-1.0.1-macOS-Universal.pkg` | Guided macOS Installer wizard | Universal (`x86_64` macOS 10.15+, `arm64` macOS 11.0+) |
| `SHA256SUMS.txt` | Verify installer integrity | SHA-256 checksums |

Because this is an independent open-source build signed ad-hoc, if macOS Gatekeeper prompts on first launch, right-click the app in `/Applications` and choose **Open**, or run:

```bash
xattr -dr com.apple.quarantine "/Applications/OpenPhone Legacy Patcher.app"
```

When launched from `/Applications`, the app automatically syncs its bundled payload into `~/Library/Application Support/OpenPhone Legacy Patcher/` while preserving your downloaded firmware (`deps/`), cached boot files (`boot_*/`), and SSH keys across app updates.

---

## Screenshots

| English Interface (Dark Mode) | Persian RTL Interface (Dark Mode) |
|:-----------------------------:|:---------------------------------:|
| ![OpenPhone Legacy Patcher English Dark Mode](docs/screenshots/main-en-dark.png) | ![OpenPhone Legacy Patcher Persian RTL Dark Mode](docs/screenshots/main-fa-dark.png) |

| English Interface (Light Mode) | Post-Install Live SSH Patcher | Settings & Maintenance (Persian RTL) |
|:------------------------------:|:-----------------------------:|:------------------------------------:|
| ![OpenPhone Legacy Patcher English Light Mode](docs/screenshots/main-en-light.png) | ![Live SSH Patcher Sheet](docs/screenshots/live-patch-en.png) | ![Settings Sheet Persian RTL](docs/screenshots/settings-fa.png) |

### Running on iPhone 7 & iPhone 7 Plus Hardware

| iOS 18 Home Screen | Settings / About |
|:------------------:|:----------------:|
| ![iPhone 7 and 7 Plus running iOS 18 Home Screen](.photos/IMG_5138.jpg) | ![iPhone 7 and 7 Plus iOS 18 About Screen](.photos/IMG_5137.jpg) |

---

## Supported Hardware & Requirements

| Model | Board | Device | Baseband Modem | Status |
|-------|-------|--------|----------------|--------|
| `iPhone9,1` | `D10AP` | iPhone 7 | Qualcomm (`Mav16`) | Supported |
| `iPhone9,3` | `D101AP` | iPhone 7 | Intel (`ICE16`) | Supported |
| `iPhone9,2` | `D11AP` | iPhone 7 Plus | Qualcomm (`Mav16`) | Supported |
| `iPhone9,4` | `D111AP` | iPhone 7 Plus | Intel (`ICE16`) | Supported |

Host Mac requirements:
- macOS **10.15 Catalina** through **macOS 15 Sequoia** (Intel `x86_64` or Apple Silicon `arm64`)
- Xcode Command Line Tools (`xcode-select --install`) for building from source or running shell tools
- Lightning cable (USB-A or USB-C) and approximately 20 GB of free disk space for first-run firmware caching
- Target device must start on **iOS 15.8.8** (`19H422`), already activated

---

## Key Technical Fixes

| Subsystem | Problem Solved | Fix Included |
|-----------|----------------|--------------|
| **Thermal Management** | Premature "iPhone Needs to Cool Down" warnings at 53C and missing thermal product class | `tools/thermalfix/patch_thermalmonitord18.py` maps all four boards to the concrete `J171` (`T8010`) subclass. `sync_hotspots.py` and `D20AP-Info.plist` restore stock iPhone 7 thresholds (`THERMAL_TRAP_LOAD=58`, `THERMAL_TRAP_SLEEP=60`, `target=48/45`). |
| **CarPlay CPU Spin-Loop** | `audiomxd` burned constant idle CPU retrying CarPlay `-16713` every 1 ms | `audiofix.dylib` adds `"CarPlay"` to `com.apple.mediaexperience` `EndpointManagerDenyList`, stopping idle retries cleanly. |
| **AirPods & Bluetooth Audio** | Connecting AirPods caused `audiomxd` to crash-loop every 5 s (`SIGTRAP`), hiding the headphone icon and hanging apps on a white screen (`0x8BADF00D`) | `tools/audiofix/patch_virtualaudio.py` patches the premature `CFRelease` (`bl ~CACFObject` -> `nop`) in `VirtualAudio.plugin`'s `'avap'` property handler (`Device_BluetoothUnified_Aspen.cpp:409`). |
| **Call Audio & Uplink Mic** | `libAudioDSP` fell back to default config, causing `-20 dB` speakerphone loss, and `TuningPListMgr` rejected symlinked `d79-*` uplink strips | `audiofix.dylib` seeds `hw_enum = 26` (`D79AP`) and sets `vp_force_version = 5`. `tools/audiofix/sync_d79_tunings.py` writes real `d79-*` / `d79_*` plists in `VPV5/`, `AU/`, and `VAD/` with matching `"name"` and `"displayname"` fields so `AGCV2`, 4-mic FIRs, and TX EQ load cleanly. |
| **Qualcomm SMS** | Qualcomm `D10/D11` devices could cache restricted iPad SMS capabilities | `tools/bbspoof/bbspoof.c` seeds non-scalar C++ vector getters (`getSupportedMessageModes`, `getSupportedMTSMSTypes`) while the donor iPhone identity is active. |
| **APFS Baseband Layout** | Hardware/FactoryData partition index differs across iOS 15.8.8 layouts | `install_baseband_links` in `run.tool` discovers the `Hardware` volume by name (`disk0s1s7`, with fallback to `disk0s1s5`). |
| **DFU & USB-C Reliability** | Re-runs stalled on already-pwned DFU or slow USB-C re-enumeration | `run.tool` detects `YOLO:checkra1n`, uses `poll_for_dfu`, and guides cable replug after LLB handoff. |
| **Live Post-Install Patching** | Applying fixes after installation previously required manual SSH commands | `tools/live_patch/live_patch.sh` and `usbmux_proxy.py` provide one-command USB or Wi-Fi SSH patching and diagnostics while preserving `.orig` backups. |

---

## Command-Line & Developer Usage

### Full Build, Install, or Tethered Boot

```bash
git clone https://github.com/Alisina7/OpenPhone-Legacy-Patcher.git
cd OpenPhone-Legacy-Patcher
./run.tool
```

Useful environment flags:

| Flag | Description |
|------|-------------|
| `NO_WATCH=1` | Skip the Watch app overlay |
| `NO_JOURNAL=1` | Skip the Journal app overlay |
| `RD17=1` | Offer the one-time Data volume split |
| `CELL_ONLY=1` | Reinstall cellular setup only |
| `KC_ONLY=1` | Replace the kernelcache only |
| `SSH_INSTALL=1` | Install or repair SSH on port 2222 (`=remove` uninstalls) |
| `BOOT_ARGS="..."` | Override default kernel boot arguments |

### Live Post-Install Patcher (SSH)

```bash
# Run read-only health diagnostics over USB
./tools/live_patch/live_patch.sh --mode usb --key artifacts/portssh_key --diag

# Apply thermal, audio, and Qualcomm SMS patches over USB
./tools/live_patch/live_patch.sh --mode usb --key artifacts/portssh_key --all

# Restart audiomxd over Wi-Fi to clear stuck haptic state
./tools/live_patch/live_patch.sh --mode wifi --host 192.168.1.50 --key artifacts/portssh_key --restart-audio
```

### Build Universal App & Installers from Source

```bash
# Build GUI app only (developer mode next to run.tool)
./app/build_app.sh

# Build standalone app with bundled Payload, .dmg, .pkg, and SHA256SUMS.txt
./app/build_installer.sh
```

---

## Frequently Asked Questions (FAQ)

### What is OpenPhone Legacy Patcher?
OpenPhone Legacy Patcher is an open-source macOS application and command-line suite for installing, booting, and patching iOS 18.7.12 (`22H390`) on iPhone 7 and iPhone 7 Plus (`A10 / T8010`). It bundles a Universal AppKit GUI, live SSH patching tools, and verified thermal, audio, and SMS fixes.

### Which macOS versions and Macs are supported?
The prebuilt Universal 2 `.dmg` and `.pkg` installers support both Intel Macs running **macOS 10.15 Catalina** or later and Apple Silicon Macs running **macOS 11.0 Big Sur** through **macOS 15 Sequoia**. The interface uses native AppKit with zero third-party runtime dependencies.

### Does OpenPhone Legacy Patcher support iPhone 7 Qualcomm (`iPhone9,1`)?
Yes. All four iPhone 7 and 7 Plus variants (`iPhone9,1 D10AP`, `iPhone9,3 D101AP`, `iPhone9,2 D11AP`, and `iPhone9,4 D111AP`) are supported, including Qualcomm `Mav16` SMS vector seeding and dynamic `Hardware` APFS volume detection.

### Is the iOS 18 boot untethered or tethered?
It is strictly **tethered**. The A10/T8010 hardware BootROM enforces Apple digital signatures on every cold boot, so any reboot or power-off requires booting the device from DFU mode using OpenPhone Legacy Patcher and your Mac's cached `boot_<ECID>/` directory.

### Why did earlier iOS 18 builds show "iPhone Needs to Cool Down" too early?
Older thermal configs reused iPhone 8 (`D20AP`) hotspot thresholds (`53C` load trap / `55C` sleep trap), which triggered the Cool Down screen roughly 5 degrees Celsius earlier than stock iPhone 7 hardware. OpenPhone Legacy Patcher restores the stock `58C` / `60C` thresholds and retargets `thermalmonitord` to `J171`.

### Does the app support Persian (Farsi) and right-to-left (RTL) layouts?
Yes. OpenPhone Legacy Patcher supports 7 languages out of the box: English, Persian (`فارسی`), Arabic (`العربية`), German, Spanish, Turkish, and Simplified Chinese. Switching to Persian or Arabic mirrors the interface to right-to-left immediately while keeping monospaced terminal logs left-to-right.

### Are Apple firmware files or private SSH keys included in the download?
No. Downloaded firmware (`deps/`), temporary build folders (`temp/`), per-device boot files (`boot_*/`), and private SSH keys (`artifacts/portssh_key*`) are excluded from both the repository and installers. Required components are fetched locally on first install and a unique SSH key is generated per Mac.

---

## Repository Layout

```text
OpenPhone-Legacy-Patcher/
├── app/                            # Swift + AppKit GUI, icon & banner generators, DMG/PKG scripts
│   ├── Resources/                  # AppIcon & 1280x640 social preview generators
│   ├── Sources/                    # Catalina+ Universal AppKit source files (7 languages)
│   ├── build_app.sh                # Universal 2 app builder (--bundle-payload supported)
│   └── build_installer.sh          # Produces .dmg, .pkg, and SHA256SUMS.txt
├── artifacts/                      # Kernelcaches, dylibs, thermal plists, host tools
├── docs/screenshots/               # Retina UI screenshots and social preview banner
├── tools/
│   ├── audiofix/                   # CarPlay -16713, AirPods VirtualAudio, VoiceProcessor/D79 fix
│   ├── bbspoof/                    # Cellular & Qualcomm SMS vector seeding
│   ├── live_patch/                 # USB/Wi-Fi SSH live patcher & usbmuxd proxy
│   ├── thermalfix/                 # thermalmonitord18 patch & hotspot sync script
│   └── ...                         # Additional hardware adaptation tools
├── run.tool                        # Core build, install, and tethered boot engine
├── llms.txt                        # Machine-readable project summary for AI crawlers
├── CITATION.cff                    # Structured citation metadata
├── CHANGELOG.md
├── LICENSE
└── README.md
```

---

## راهنمای فارسی

**OpenPhone Legacy Patcher** یک ابزار متن‌باز بومی برای **macOS 10.15 کاتالینا به بالا** (اینتل `x86_64` و اپل سیلیکون `arm64`) است که برای نصب، بوت تترد و پچ زنده **iOS 18.7.12** روی **آیفون ۷ و ۷ پلاس** (`D10`, `D101`, `D11`, `D111`) طراحی شده است.

### نصب سریع روی مک
1. یکی از فایل‌های نصبی `OpenPhone-Legacy-Patcher-1.0.1-macOS-Universal.dmg` یا `.pkg` را از بخش [Releases](https://github.com/Alisina7/OpenPhone-Legacy-Patcher/releases/latest) دانلود کنید.
2. اپلیکیشن را در پوشه `Applications` نصب و اجرا کنید.
3. از منوی زبان در بالای صفحه می‌توانید رابط کاربری را به **فارسی (راست‌به‌چپ کامل)** تغییر دهید.
4. فایل‌های دانلودی سنگین و کلید خصوصی در ریپازیتوری قرار ندارند؛ همه‌چیز در اولین اجرا داخل `~/Library/Application Support/OpenPhone Legacy Patcher/` ساخته و ذخیره می‌شود.

### مهم‌ترین بهبودهای این نسخه
- رفع ارور زودهنگام **Cool Down** با بازگرداندن آستانه‌های دمایی فابریک آیفون ۷ (`58°C` / `60°C`) و اتصال `thermalmonitord` به کلاس `J171`.
- افزودن `audiofix.dylib` برای حذف لوپ `CarPlay -16713` و فعال‌سازی تیونینگ اصلی تماس و بلندگو (`D79` / `VPV5` / `AU` / `VAD`).
- رفع کرش‌لوپ `audiomxd` هنگام اتصال ایرپاد (`patch_virtualaudio.py` روی `VirtualAudio.plugin`) و رفع صفحه سفید شدن برنامه‌ها و نیامدن آیکون هدفون.
- جایگزینی لینک‌های `d79-*` با فایل‌های واقعی هم‌نام (`sync_d79_tunings.py`) برای بارگذاری کامل `AGCV2`، فیلترهای ۴ میکروفون و افزایش کیفیت صدای ارسالی تماس.
- رفع مشکل پیامک روی مودم کوالکام (`bbspoof.dylib`).
- تشخیص خودکار پارتیشن `Hardware` و بهبود پایداری `DFU` روی مک‌های `USB-C`.
- ابزار پچ زنده از طریق USB یا Wi-Fi SSH با حفظ نسخه پشتیبان `.orig`.

توجه: به دلیل بررسی امضای دیجیتال اپل توسط `BootROM` سخت‌افزاری تراشه `A10`، این پورت همیشه **تترد (Tethered)** است و پس از خاموش شدن گوشی باید دوباره از طریق کابل و حالت `DFU` بوت شود.
