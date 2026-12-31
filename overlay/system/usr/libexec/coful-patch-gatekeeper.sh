#!/bin/sh
# Early boot patch for Trustonic libMcGatekeeper.so on Motorola Moto G31 (coful).
#
# Runs from coful-load-vendor-modules.sh AFTER mount-android-partitions.service
# mounts /android/vendor and BEFORE lxc-android-config.service starts Android LXC.
# Because /android/vendor is rbind-mounted into the Android container, the
# patched library is active on vendor.gatekeeper-1-0's very first start, even
# immediately after a clean fastboot -w format.
#
# In TeeSession::Enroll(), Trustonic checks that both pointer and length are
# zero when currentPasswordHandle / currentPassword are empty. HIDL / libgbinder
# sends a non-NULL pointer with length 0, causing ERROR_GENERAL_FAILURE (-1)
# and breaking fingerprint enrollment under biometryd.

TARGET="$(readlink -f /android/vendor/lib64/hw/gatekeeper.trustonic.so 2>/dev/null || true)"
if [ -z "$TARGET" ] || [ ! -f "$TARGET" ]; then
    TARGET="/android/vendor/lib64/hw/libMcGatekeeper.so"
fi

if [ ! -f "$TARGET" ]; then
    exit 0
fi

if mountpoint -q "$TARGET" 2>/dev/null; then
    exit 0
fi

# /run is mounted noexec on Ubuntu Touch; use /userdata or fallback /tmp.
if [ -d /userdata ] && [ -w /userdata ]; then
    DST="/userdata/.coful-libMcGatekeeper.so"
else
    DST="/tmp/.coful-libMcGatekeeper.so"
fi

if ! python3 - "$TARGET" "$DST" <<'PY'
import os
import struct
import sys

src, dst = sys.argv[1], sys.argv[2]
data = bytearray(open(src, 'rb').read())
if data[:4] != b'\x7fELF' or data[4] != 2 or data[5] != 1:
    sys.exit(1)

e_phoff = struct.unpack_from('<Q', data, 32)[0]
e_phentsize, e_phnum = struct.unpack_from('<HH', data, 54)

def va_to_off(va):
    for i in range(e_phnum):
        off = e_phoff + i * e_phentsize
        p_type, _flags, p_offset, p_vaddr, _paddr, p_filesz, _memsz, _align = struct.unpack_from('<IIQQQQQQ', data, off)
        if p_type == 1 and p_vaddr <= va < p_vaddr + p_filesz:
            return p_offset + (va - p_vaddr)
    return None

patches = [
    (0x3108, 0x1a9f17e8, 0x52800028),  # cset w8, eq -> mov w8, #1
    (0x311c, 0x1a9f17e9, 0x52800029),  # cset w9, eq -> mov w9, #1
]

for va, old, new in patches:
    foff = va_to_off(va)
    if foff is None:
        sys.exit(1)
    cur = struct.unpack_from('<I', data, foff)[0]
    if cur != old:
        sys.exit(1)
    struct.pack_into('<I', data, foff, new)

tmp = dst + '.tmp'
with open(tmp, 'wb') as f:
    f.write(data)
os.chmod(tmp, 0o644)
os.chown(tmp, 0, 0)
os.replace(tmp, dst)
PY
then
    exit 0
fi

mount --bind "$DST" "$TARGET" 2>/dev/null || exit 0
mount -o remount,bind,ro "$TARGET" 2>/dev/null || true

exit 0
