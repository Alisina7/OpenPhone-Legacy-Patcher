#!/usr/bin/env python3
"""Create real d79-* / d79_* tuning plists from iPhone 7/7 Plus (D10/D11) tunings.

libAudioDSP.dylib's TuningPListMgr.cpp:424 strictly verifies that each tuning plist's
internal "name" (and "displayname") field matches its filename on disk. Symlinking
d79-*.austrip -> d10-*.austrip fails that check and returns NULL for uplink DSP chains
(AGCV2, 4-mic FIR filters, beamformer, TX EQ), leaving call uplink mic gain low.

This script writes real copies (never touching original d10/d11 files) with top-level
"name" and "displayname" rewritten to the d79 prefix across VPV5/, AU/, and VAD/.

Usage:
  sync_d79_tunings.py <board_tunings_dir> <board_low> [--out-dir <staging_dir>]
"""

import argparse
import os
import plistlib
import sys

SUBDIRS = (
    ("VPV5", "-"),
    ("AU", "-"),
    ("VAD", "_"),
)


def rewrite_plist(raw: bytes, old_prefix: str, new_prefix: str) -> bytes:
    try:
        obj = plistlib.loads(raw)
    except Exception:
        return raw
    if not isinstance(obj, dict):
        return raw

    changed = False
    for key in ("name", "displayname"):
        val = obj.get(key)
        if isinstance(val, str) and val.startswith(old_prefix):
            obj[key] = new_prefix + val[len(old_prefix) :]
            changed = True

    if not changed:
        return raw

    fmt = plistlib.FMT_BINARY if raw.startswith(b"bplist00") else plistlib.FMT_XML
    return plistlib.dumps(obj, fmt=fmt, sort_keys=False)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate rewritten d79 audio tuning plists.")
    parser.add_argument("board_tunings_dir", help="Source board directory (e.g. .../Tunings/D10)")
    parser.add_argument("board_low", help="Lowercase source board prefix (e.g. d10 or d11)")
    parser.add_argument("--out-dir", help="Optional staging output directory for generated d79 files")
    args = parser.parse_args()

    src_root = args.board_tunings_dir
    board_low = args.board_low.lower()
    out_root = args.out_dir if args.out_dir else src_root

    if not os.path.isdir(src_root):
        print(f"ERROR: directory not found: {src_root}", file=sys.stderr)
        return 1

    total = 0
    for sub, sep in SUBDIRS:
        src_dir = os.path.join(src_root, sub)
        if not os.path.isdir(src_dir):
            continue
        dst_dir = os.path.join(out_root, sub)
        os.makedirs(dst_dir, exist_ok=True)
        old_prefix = board_low + sep
        new_prefix = "d79" + sep
        count = 0

        for name in sorted(os.listdir(src_dir)):
            if not name.startswith(old_prefix):
                continue
            src_path = os.path.join(src_dir, name)
            if os.path.islink(src_path) or not os.path.isfile(src_path):
                continue

            dst_name = new_prefix + name[len(old_prefix) :]
            dst_path = os.path.join(dst_dir, dst_name)
            if os.path.islink(dst_path):
                os.unlink(dst_path)

            with open(src_path, "rb") as f:
                raw = f.read()
            out_bytes = rewrite_plist(raw, old_prefix, new_prefix)

            with open(dst_path, "wb") as f:
                f.write(out_bytes)
            os.chmod(dst_path, 0o644)
            count += 1

        total += count
        print(f"[audio] {sub}: wrote {count} real {new_prefix}* tuning file(s)")

    if total == 0:
        print(f"ERROR: no {board_low} tuning files found in {src_root}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
