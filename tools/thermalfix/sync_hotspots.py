#!/usr/bin/env python3
"""sync_hotspots.py <ios15_board_thermal_plist> <target_staged_plist>

Copy stock iOS 15 board hotspot trap/target thresholds into the staged iOS 18
thermal monitor plist so iPhone 7 / 7 Plus boards do not trigger premature
Cool Down lockouts from iPhone 8 (D20/D21) thresholds.

Idempotent: leaves keys unchanged if absent from either plist.
"""
import plistlib
import sys

KEYS = (
    "target",
    "THERMAL_TRAP_LOAD",
    "THERMAL_TRAP_SLEEP",
    "ForcedThermalLevelTarget0",
    "ForcedThermalLevelTarget1",
    "ForcedThermalPressureLevelLightTarget",
)


def main():
    if len(sys.argv) != 3:
        sys.stderr.write("usage: sync_hotspots.py <ios15_thermal_plist> <target_plist>\n")
        sys.exit(2)

    src_path, dst_path = sys.argv[1], sys.argv[2]
    with open(src_path, "rb") as f:
        src = plistlib.load(f)
    with open(dst_path, "rb") as f:
        dst = plistlib.load(f)

    src_hs = src.get("hotspots")
    dst_hs = dst.get("hotspots")
    if not isinstance(src_hs, list) or not isinstance(dst_hs, list):
        print("sync_hotspots: missing hotspots array; skipped")
        return

    updated = 0
    for idx in (1, 2):
        if idx >= len(src_hs) or idx >= len(dst_hs):
            continue
        if not isinstance(src_hs[idx], dict) or not isinstance(dst_hs[idx], dict):
            continue
        for key in KEYS:
            if key in src_hs[idx] and key in dst_hs[idx]:
                old_val = dst_hs[idx][key]
                new_val = src_hs[idx][key]
                if old_val != new_val:
                    dst_hs[idx][key] = new_val
                    updated += 1
                    print(f"sync_hotspots: hotspots[{idx}].{key}: {old_val} -> {new_val}")

    if updated:
        with open(dst_path, "wb") as f:
            plistlib.dump(dst, f, fmt=plistlib.FMT_BINARY)
        print(f"sync_hotspots: updated {updated} threshold(s) in {dst_path}")
    else:
        print("sync_hotspots: thresholds already match")


if __name__ == "__main__":
    main()
