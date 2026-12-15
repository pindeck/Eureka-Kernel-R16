#!/bin/bash
# Package the two flashable AnyKernel3 zips for the Galaxy A10:
#   ..._APatch.zip  — Image pre-patched with the EFAULT-fixed kpimg
#   ..._NoRoot.zip  — byte-same clean kernel, unpatched
#
# Prereqs: scripts/build_a10.sh image + dtb already ran (Image + dtb.img +
# dtbo.img staged in kernel_zip/anykernel/), apatch/bin/kpimg-0.13.9-EFAULTfix
# built (apatch/build_kpimg.sh).
#
# Usage: bash scripts/package_zips.sh <output-dir> [SuperKey]
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTDIR="${1:?usage: package_zips.sh <output-dir> [superkey]}"
SKEY="${2:-${APATCH_SUPERKEY:-EurekaA10APatch}}"
AK="$ROOT/kernel_zip/anykernel"
NAME="Eureka_R16_A10_QRS_DTB5-StabilityV2_Enforcing"

mkdir -p "$OUTDIR"

# sanity: artifacts present
for f in Image dtb.img dtbo.img anykernel.sh; do
	[ -f "$AK/$f" ] || { echo "missing $AK/$f - run scripts/build_a10.sh first"; exit 1; }
done
[ -f "$ROOT/apatch/bin/kpimg-0.13.9-EFAULTfix" ] || {
	echo "missing kpimg - run apatch/build_kpimg.sh first"; exit 1; }

clean_image="$ROOT/out/arch/arm64/boot/Image"

# ---- NoRoot zip (clean image) ----
rm -f "$AK/tools/apatch_info.txt"
cp -f "$clean_image" "$AK/Image"
( cd "$AK" && rm -f "$OUTDIR/${NAME}_NoRoot.zip" && \
  zip -qr9 "$OUTDIR/${NAME}_NoRoot.zip" . -x "placeholder" )
echo ">>> ${NAME}_NoRoot.zip: $(stat -c%s "$OUTDIR/${NAME}_NoRoot.zip") bytes"

# ---- APatch zip (pre-patched image + marker) ----
bash "$ROOT/apatch/patch_image.sh" "$clean_image" "$AK/Image" "$SKEY"
printf '%s' "$SKEY" > "$AK/tools/apatch_info.txt"
( cd "$AK" && rm -f "$OUTDIR/${NAME}_APatch.zip" && \
  zip -qr9 "$OUTDIR/${NAME}_APatch.zip" . )
rm -f "$AK/tools/apatch_info.txt"
cp -f "$clean_image" "$AK/Image"    # leave the tree clean
echo ">>> ${NAME}_APatch.zip: $(stat -c%s "$OUTDIR/${NAME}_APatch.zip") bytes"

echo ">>> checksums:"
( cd "$OUTDIR" && md5sum "${NAME}_APatch.zip" "${NAME}_NoRoot.zip" | tee md5sums.txt && \
  sha256sum "${NAME}_APatch.zip" "${NAME}_NoRoot.zip" | tee -a sha256sums.txt )
