#!/bin/sh
# Runtime patch for Trustonic libMcGatekeeper.so on Motorola Moto G31 (coful).
#
# In TeeSession::Enroll(), Trustonic checks that both pointer and length are
# zero when currentPasswordHandle / currentPassword are empty. HIDL / libgbinder
# sends a non-NULL pointer with length 0, causing ERROR_GENERAL_FAILURE (-1)
# and breaking fingerprint enrollment under biometryd.
#
# This script patches only those two ARM64 cset instructions to mov w8/w9, #1
# in a temporary copy under /data/local/tmp and bind-mounts it inside the
# Android LXC container before restarting vendor.gatekeeper-1-0.

if ! lxc-info -n android -s 2>/dev/null | grep -q RUNNING; then
    exit 0
fi

if lxc-attach -n android -- grep -q McGatekeeper /proc/mounts 2>/dev/null; then
    exit 0
fi

REAL_PATH="$(lxc-attach -n android -- readlink -f /vendor/lib64/hw/gatekeeper.trustonic.so 2>/dev/null || true)"
if [ -z "$REAL_PATH" ]; then
    REAL_PATH="/vendor/lib64/hw/libMcGatekeeper.so"
fi

SRC="/var/lib/lxc/android/rootfs${REAL_PATH}"
DST="/var/lib/lxc/android/rootfs/data/local/tmp/libMcGatekeeper.so"
if [ ! -f "$SRC" ] || [ ! -d "$(dirname "$DST")" ]; then
    exit 0
fi

if ! python3 - "$SRC" "$DST" <<'PY'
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

lxc-attach -n android -- sh -c "
    mount --bind /data/local/tmp/libMcGatekeeper.so '$REAL_PATH' || exit 0
    stop vendor.gatekeeper-1-0 2>/dev/null || true
    sleep 0.5
    start vendor.gatekeeper-1-0 2>/dev/null || true
" 2>/dev/null || true

exit 0
