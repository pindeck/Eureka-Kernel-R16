#!/bin/bash
# Patch a clean kernel Image with the EFAULT-fixed kpimg via the official
# kptools 0.13.9, then verify the result.
#
# Usage: bash apatch/patch_image.sh <Image-clean> <Image-patched-out> [SuperKey]
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="${1:?usage: patch_image.sh <Image> <out> [superkey]}"
OUT="${2:?usage: patch_image.sh <Image> <out> [superkey]}"
SKEY="${3:-${APATCH_SUPERKEY:-EurekaA10APatch}}"

KPTOOLS="$ROOT/apatch/bin/kptools-linux"
KPIMG="$ROOT/apatch/bin/kpimg-0.13.9-EFAULTfix"

[ -x "$KPTOOLS" ]  || { echo "missing $KPTOOLS"; exit 1; }
[ -f "$KPIMG" ]   || { echo "missing $KPIMG (run apatch/build_kpimg.sh)"; exit 1; }

echo ">>> patching $IMAGE -> $OUT (SuperKey: $SKEY)"
"$KPTOOLS" -p --image "$IMAGE" --skey "$SKEY" --kpimg "$KPIMG" --out "$OUT"

echo ">>> kptools -l on the patched image:"
"$KPTOOLS" -l --image "$OUT"

echo ">>> round-trip check (unpatch must reproduce the clean image byte-for-byte)"
TMP=$(mktemp /tmp/Image.unpatched.XXXX)
"$KPTOOLS" -u --image "$OUT" --out "$TMP"
if cmp -s "$TMP" "$IMAGE"; then
	echo ">>> round-trip OK: sha256 $(sha256sum "$IMAGE" | cut -d' ' -f1) on both sides"
	rm -f "$TMP"
else
	echo ">>> ROUND-TRIP MISMATCH"; exit 1
fi
