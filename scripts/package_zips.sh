#!/bin/bash
# Package the two flashable AnyKernel3 zips for the Galaxy A10:
#   ..._APatch.zip  — Image pre-patched with the EFAULT-fixed kpimg
#   ..._NoRoot.zip  — byte-same clean kernel, unpatched
#
# SysDTB packaging (default): the zip contains ONLY the kernel Image.
# dtb.img / dtbo.img are NOT included and NOT flashed — the kernel uses
# the dtb/dtbo partitions already on the device (stock / previous ROM).
# This avoids the stuck-at-Samsung-logo brick when the flashed Eureka
# DTB (AOSP-QRS variant + Stability clocks) doesn't match the ROM.
# Set WITH_DTB=1 to build the old variant that ships+flashes dtb/dtbo.
#
# Prereqs: scripts/build_a10.sh image already ran (Image staged in
# kernel_zip/anykernel/), apatch/bin/kpimg-0.13.9-EFAULTfix built
# (apatch/build_kpimg.sh).
#
# Usage: [WITH_DTB=1] bash scripts/package_zips.sh <output-dir> [SuperKey]
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTDIR="${1:?usage: package_zips.sh <output-dir> [superkey]}"
SKEY="${2:-${APATCH_SUPERKEY:-EurekaA10APatch}}"
AK="$ROOT/kernel_zip/anykernel"

if [ -n "$ZIP_NAME" ]; then
        NAME="$ZIP_NAME"
elif [ "${WITH_DTB:-0}" = "1" ]; then
        NAME="Eureka_R16_A10_QRS_DTB5-StabilityV2_Enforcing"
else
        NAME="Eureka_R16_A10_SysDTB_Enforcing"
fi

mkdir -p "$OUTDIR"

# sanity: artifacts present
[ -f "$AK/Image" ] || { echo "missing $AK/Image - run scripts/build_a10.sh first"; exit 1; }
[ -f "$AK/anykernel.sh" ] || { echo "missing $AK/anykernel.sh"; exit 1; }
[ -f "$ROOT/apatch/bin/kpimg-0.13.9-EFAULTfix" ] || {
        echo "missing kpimg - run apatch/build_kpimg.sh first"; exit 1; }
if [ "${WITH_DTB:-0}" = "1" ]; then
        for f in dtb.img dtbo.img; do
                [ -f "$AK/$f" ] || { echo "missing $AK/$f - run scripts/build_a10.sh dtb first"; exit 1; }
        done
fi

clean_image="$ROOT/out/arch/arm64/boot/Image"

# stage dtb files in or out of the zip payload
if [ "${WITH_DTB:-0}" = "1" ]; then
        rm -f "$AK/.nodtb" 2>/dev/null || true
else
        # keep the tree copies, just hide them from the zip
        for f in dtb.img dtbo.img; do
                [ -f "$AK/$f" ] && mv -f "$AK/$f" "$AK/$f.hidden"
        done
fi

restore_dtb() {
        for f in dtb.img dtbo.img; do
                [ -f "$AK/$f.hidden" ] && mv -f "$AK/$f.hidden" "$AK/$f"
        done
}
trap restore_dtb EXIT

# ---- NoRoot zip (clean image) ----
rm -f "$AK/tools/apatch_info.txt"
cp -f "$clean_image" "$AK/Image"
( cd "$AK" && rm -f "$OUTDIR/${NAME}_NoRoot.zip" && \
  zip -qr9 "$OUTDIR/${NAME}_NoRoot.zip" . -x "placeholder" -x "*.hidden" )
echo ">>> ${NAME}_NoRoot.zip: $(stat -c%s "$OUTDIR/${NAME}_NoRoot.zip") bytes"

# ---- APatch zip (pre-patched image + marker) ----
bash "$ROOT/apatch/patch_image.sh" "$clean_image" "$AK/Image" "$SKEY"
printf '%s' "$SKEY" > "$AK/tools/apatch_info.txt"
( cd "$AK" && rm -f "$OUTDIR/${NAME}_APatch.zip" && \
  zip -qr9 "$OUTDIR/${NAME}_APatch.zip" . -x "*.hidden" )
rm -f "$AK/tools/apatch_info.txt"
cp -f "$clean_image" "$AK/Image"    # leave the tree clean
echo ">>> ${NAME}_APatch.zip: $(stat -c%s "$OUTDIR/${NAME}_APatch.zip") bytes"

echo ">>> checksums:"
( cd "$OUTDIR" && md5sum "${NAME}_APatch.zip" "${NAME}_NoRoot.zip" | tee md5sums.txt && \
  sha256sum "${NAME}_APatch.zip" "${NAME}_NoRoot.zip" | tee -a sha256sums.txt )
