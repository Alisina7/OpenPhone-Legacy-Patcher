#!/usr/bin/env python3
"""Patch iOS 15.8.8 VirtualAudio.plugin to fix the Bluetooth 'avap' use-after-release crash.

In Device_BluetoothUnified_Aspen.cpp:409, VirtualAudio queries the HAL property 'avap'
(kAudioBluetoothPropertyAvailableAudioProfiles) from iOS 18's BTAudioHALPlugin.driver,
which returns a freshly retained CFMutableArray (retainCount == 1). VirtualAudio wraps
x21 in a temporary CACFObject and immediately destroys it (bl ~CACFObject -> CFRelease)
before passing x21 to CACFArray -> CFArrayGetCount, triggering SIGTRAP:
"CF objects must have a non-zero isa" inside audiomxd every 5 seconds when AirPods connect.

Replacing the premature `bl ~CACFObject` with `nop` keeps x21 alive until its real
cleanup at the end of the block (no crash and no leak).

Exit codes:
  0: patched successfully
  2: already patched (idempotent)
  1: pattern not found, ambiguous, or I/O error
"""

import struct
import sys

# Prefix (16 bytes):
#   ldr  x21, [x8]
#   str  xzr, [x8]
#   stp  x9, x21, [sp, #80]
#   add  x0, sp, #80
PREFIX = bytes.fromhex(
    "150140f9"
    "1f0100f9"
    "e95705a9"
    "e0430191"
)
# Instruction immediately following the target slot (at prefix + 20):
#   add  x0, sp, #8
AFTER_SLOT = bytes.fromhex("e0230091")
# Reuse of x21 within the next 32 bytes (prefix + 28 .. prefix + 60):
#   str  x21, [sp, #80]
REUSE_X21 = bytes.fromhex("f52b00f9")

ARM64_NOP = 0xD503201F
ARM64_NOP_BYTES = struct.pack("<I", ARM64_NOP)


def is_bl(insn: int) -> bool:
    return (insn & 0xFC000000) == 0x94000000


def find_target(data: bytes):
    matches = []
    start = 0
    while True:
        idx = data.find(PREFIX, start)
        if idx == -1:
            break
        start = idx + 4
        slot_off = idx + len(PREFIX)
        if slot_off + 44 > len(data):
            continue
        if data[slot_off + 4 : slot_off + 8] != AFTER_SLOT:
            continue
        insn1, = struct.unpack_from("<I", data, slot_off)
        insn2, = struct.unpack_from("<I", data, slot_off + 8)
        if not is_bl(insn2):
            continue
        window = data[slot_off + 12 : slot_off + 44]
        if REUSE_X21 not in window:
            continue
        if insn1 == ARM64_NOP:
            matches.append((slot_off, "patched", insn1, insn2))
        elif is_bl(insn1):
            # Both `bl` instructions must target the exact same ~CACFObject symbol.
            if (insn2 & 0x03FFFFFF) == (((insn1 & 0x03FFFFFF) - 2) & 0x03FFFFFF):
                matches.append((slot_off, "unpatched", insn1, insn2))
    return matches


def main() -> int:
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} <input_VirtualAudio> <output_VirtualAudio>", file=sys.stderr)
        return 1

    in_path, out_path = sys.argv[1], sys.argv[2]
    try:
        with open(in_path, "rb") as f:
            data = bytearray(f.read())
    except OSError as exc:
        print(f"ERROR: failed to read {in_path}: {exc}", file=sys.stderr)
        return 1

    matches = find_target(data)
    if len(matches) != 1:
        print(
            f"ERROR: expected exactly 1 VirtualAudio 'avap' match, found {len(matches)}",
            file=sys.stderr,
        )
        return 1

    slot_off, state, insn1, insn2 = matches[0]
    if state == "patched":
        print(f"VirtualAudio already patched at 0x{slot_off:x} (nop)")
        return 2

    data[slot_off : slot_off + 4] = ARM64_NOP_BYTES
    try:
        with open(out_path, "wb") as f:
            f.write(data)
    except OSError as exc:
        print(f"ERROR: failed to write {out_path}: {exc}", file=sys.stderr)
        return 1

    print(
        f"Patched VirtualAudio at 0x{slot_off:x}: "
        f"{insn1:08x} (bl ~CACFObject) -> {ARM64_NOP:08x} (nop)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
