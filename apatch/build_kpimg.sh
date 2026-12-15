#!/bin/bash
# Rebuild the EFAULT-fixed KernelPatch 0.13.9 payload (kpimg).
#
# The fix (see patches/0010-*.patch in the kernel repo root) makes
# compat_copy_to_user call arm64's raw __arch_copy_to_user directly:
# on this 4.4.302 Samsung tree every copy that goes through the resolved
# chain (evdev's bits_to_user) EFAULTs in the KP syscall-hook context,
# which blanked the APatch Superuser list, the su path field and the
# KernelPatch version read ("update" nag forever). Patched files live in
# apatch/KernelPatch — this script just rebuilds them.
#
# SOURCE_DATE_EPOCH pins __TIME__/__DATE__ to manager 11282's kpimg
# compile time (13:19:33 Oct 10 2026) so the manager's version check
# passes without the nag.
#
# Usage:
#   TARGET_COMPILE=<cross-prefix> bash apatch/build_kpimg.sh
#   e.g. TARGET_COMPILE=aarch64-none-elf-        (upstream bare-metal default)
#   or  TARGET_COMPILE=aarch64-buildroot-linux-gnu- (Bootlin; the Makefile
#        already carries -fno-stack-protector -fno-pie -fno-pic for that)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TC="${TARGET_COMPILE:?set TARGET_COMPILE to an aarch64 cross prefix}"
export SOURCE_DATE_EPOCH=1791638373   # -> "13:19:33 Oct 10 2026"
cd "$ROOT/apatch/KernelPatch/kernel"
PATH="$(dirname "$(command -v ${TC}gcc)"):$PATH" \
	TARGET_COMPILE="$TC" ANDROID=1 make clean
PATH="$(dirname "$(command -v ${TC}gcc)"):$PATH" \
	TARGET_COMPILE="$TC" ANDROID=1 make -j"$(nproc)"
cp -f kpimg "$ROOT/apatch/bin/kpimg-0.13.9-EFAULTfix"
echo ">>> kpimg: $(stat -c%s kpimg) bytes (expected: 296304)"
strings kpimg | grep -q "13:19:33 Oct 10 2026" \
	&& echo ">>> compile-time string OK (pairs with APatch manager 11282)" \
	|| { echo ">>> WARNING: compile-time string mismatch"; exit 1; }
