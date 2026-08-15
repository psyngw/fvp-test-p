#!/usr/bin/env python3
"""Patch AVFAudio strong -> weak link in Mach-O binaries.

Background: iOS 17+ SDK autolinks `AVFAudio.framework` (which only exists on
iOS 17+) into any binary that uses AVAudioSession. On iOS 14/15/16 that
framework does not exist, so dyld aborts at launch:

    dyld: dependent dylib '/System/Library/Frameworks/AVFAudio.framework/AVFAudio'
          not found for 'Runner.app/Runner'

Turning the load command from LC_LOAD_DYLIB into LC_LOAD_WEAK_DYLIB makes the
missing framework non-fatal: the AVAudioSession symbols degrade to NULL and
ObjC nil-messaging simply no-ops. On iOS 17+ AVFAudio still loads normally.

The patched app is built with `--no-codesign`, and TrollStore re-signs every
binary at install time, so invalidating the (absent) signature is fine.

Usage:
    python3 patch_avfaudio_weak.py <path-to-Runner.app>
"""

import os
import struct
import sys

LC_LOAD_DYLIB = 0x0000000C
LC_LOAD_WEAK_DYLIB = 0x80000018
MH_MAGIC_64 = 0xFEEDFACF
FAT_MAGIC = 0xCAFEBABE
FAT_CIGAM = 0xBEBAFECA

AVFAUDIO_MARKER = b"AVFAudio.framework/AVFAudio"


def patch_thin_macho(data, path, patched):
    if len(data) < 32:
        return False
    ncmds = struct.unpack_from("<I", data, 16)[0]
    cmd_off = 32
    changed = False
    for _ in range(ncmds):
        if cmd_off + 8 > len(data):
            break
        cmd, cmdsize = struct.unpack_from("<II", data, cmd_off)
        if cmd == LC_LOAD_DYLIB:
            name_off = struct.unpack_from("<I", data, cmd_off + 8)[0]
            name_start = cmd_off + name_off
            if 0 <= name_start < len(data):
                end = data.find(b"\x00", name_start)
                name = data[name_start:end]
                if AVFAUDIO_MARKER in name:
                    struct.pack_into("<I", data, cmd_off, LC_LOAD_WEAK_DYLIB)
                    print(f"  [patch] {path}: {name.decode()}")
                    changed = True
                    patched.append(path)
        cmd_off += cmdsize
    return changed


def patch_macho(data, path, patched):
    magic = data[:4]
    if magic == struct.pack("<I", MH_MAGIC_64):
        return patch_thin_macho(data, path, patched)
    if magic in (struct.pack("<I", FAT_MAGIC), struct.pack("<I", FAT_CIGAM)):
        print(f"  [skip] fat Mach-O (unexpected in Flutter device build): {path}")
        return False
    return False


def walk_app(app_dir, patched):
    count = 0
    for root, dirs, files in os.walk(app_dir):
        # Skip resource/asset dirs: nothing Mach-O lives there.
        dirs[:] = [d for d in dirs if d not in ("_CodeSignature", "Assets.car", "flutter_assets")]
        for f in files:
            p = os.path.join(root, f)
            if os.path.islink(p):
                continue
            try:
                with open(p, "rb") as fh:
                    data = bytearray(fh.read())
            except OSError:
                continue
            if patch_macho(data, p, patched):
                with open(p, "wb") as fh:
                    fh.write(data)
                count += 1
    return count


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    app_dir = sys.argv[1]
    if not os.path.isdir(app_dir):
        print(f"error: not a directory: {app_dir}")
        return 1
    patched = []
    count = walk_app(app_dir, patched)
    if count:
        print(f"\npatched {count} file(s):")
        for p in patched:
            print(f"  {p}")
    else:
        print("no AVFAudio references found — nothing to patch")
    return 0


if __name__ == "__main__":
    sys.exit(main())
