# Changelog

## 1.0.0 — Initial Public Release

First standalone open-source release of **OpenPhone Legacy Patcher** for installing, tethered-booting, and live-patching **iOS 18.7.12** (`22H390`) on **iPhone 7** and **iPhone 7 Plus** (`A10 / T8010`).

### macOS Application & Installers
- Built native Swift + AppKit GUI (`OpenPhone Legacy Patcher.app`) as a Universal 2 binary (`x86_64` targeting macOS 10.15 Catalina+, `arm64` targeting macOS 11.0 Big Sur+).
- Added self-contained `Contents/Resources/Payload/` sync into `~/Library/Application Support/OpenPhone Legacy Patcher/` so the app works cleanly from `/Applications` while preserving `deps/`, `boot_*/`, and SSH keys across updates.
- Added automated `.dmg`, `.pkg` (macOS Installer wizard), and `SHA256SUMS.txt` build script (`app/build_installer.sh`).
- Added live USB hardware detection (Normal iOS, Recovery, DFU, Pwned DFU, ECID, chip ID, cached boot status).
- Added interactive PTY console sheet with copy/save log and quick response buttons.
- Added 7-language localization with live RTL mirroring: English, Persian (`فارسی`), Arabic (`العربية`), German, Spanish, Turkish, and Simplified Chinese.

### Thermal Management
- Added concrete `J171` (`tm1999e121298b648399d013196e64b976`) retargeting for `D10AP/D101AP/D11AP/D111AP` in `tools/thermalfix/patch_thermalmonitord18.py`.
- Restored stock iPhone 7 hotspot trap thresholds (`THERMAL_TRAP_LOAD: 53 -> 58`, `THERMAL_TRAP_SLEEP: 55 -> 60`, `target: 46/43 -> 48/45`, `ForcedThermalLevelTarget0/1: 49/51 -> 51/53`, `ForcedThermalPressureLevelLightTarget: 40 -> 42`) in `artifacts/thermal monitor/D20AP-Info.plist`.
- Added `tools/thermalfix/sync_hotspots.py` and wired it into `run.tool`.

### Audio & Call Quality
- Added `tools/audiofix/audiofix.c`, `tools/audiofix/build.sh`, and `artifacts/audiofix.dylib` (weakly injected into `/usr/libexec/audiomxd`).
- Added `"CarPlay"` to `com.apple.mediaexperience` `EndpointManagerDenyList` to eliminate the `-16713` 1ms spin-loop and idle CPU burn.
- Seeded `libAudioDSP.dylib` writable `hw_enum` cache (`26` / `D79AP`) with prologue verification and forced `vp_force_version = 5`.
- Updated `run.tool` to create `/Library/Audio/Tunings/D79` and relative `d79-*` symlinks in both `VPV5/` and `AU/` directories.

### Cellular & SMS
- Updated `tools/bbspoof/bbspoof.c` (and rebuilt `artifacts/bbspoof.dylib`) to seed non-scalar C++ vector getters (`getSupportedMessageModes`, `getSupportedMTSMSTypes`) so Qualcomm `D10/D11` devices support full SMS functionality.
- Updated `install_baseband_links` in `run.tool` to detect the `Hardware` APFS volume by name (`disk0s1s7` on iOS 15.8.8 iPhone 7/7 Plus, fallback `disk0s1s5`).

### Boot, DFU & Live Patching
- Added `YOLO:checkra1n` pwned-DFU detection, `poll_for_dfu`, and guided USB replug prompts for USB-C and Apple Silicon Macs.
- Added `tools/live_patch/usbmux_proxy.py` and `tools/live_patch/live_patch.sh` for applying thermal, audio, SMS, `audiomxd` restart, and read-only diagnostics over USB or Wi-Fi SSH while keeping `.orig` backups.
