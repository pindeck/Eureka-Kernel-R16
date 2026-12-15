#!/bin/bash
# Eureka R16 — Samsung Galaxy A10 (SM-A105x, Exynos 7885) build script.
#
# Reproduces the R15X-series A10 build flow on the backport tree:
#   exynos7885-a10_defconfig
#     -> oneui.config -> oneui2.config -> a10fix.config -> r16.config
#     -> olddefconfig -> verify
#     -> dtb.img  (DTB 5 "Stability V2" clocks, AOSP Q/R/S variant 2,
#                  SELinux enforcing)
#     -> Image    (Proton clang 13, ThinLTO)
#
# Usage:
#   bash scripts/build_a10.sh config|dtb|image|all
#
# Env:
#   TC    toolchain dir with bin/clang (= Proton clang 13)   [required]
#   JOBS  parallel jobs                                      [nproc]
#
# The host needs bc for the HZ timeconst generation; scripts/bin/bc is a
# self-contained python shim and is put on PATH automatically.

set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DEFCONFIG=exynos7885-a10_defconfig
FRAGMENTS="oneui.config oneui2.config a10fix.config r16.config"
TC="${TC:?Set TC to the Proton clang toolchain directory (bin/clang inside)}"
JOBS="${JOBS:-$(nproc)}"

# NOTE on PATH order: system paths come FIRST. Proton clang's bin/ shadows
# the generic binutils names (ld/as/ar/nm/objdump/strip), and its cross ld
# cannot link host tools against modern glibc (RELR relocs). The system
# tools must win for host builds; clang / llvm-* / ld.lld /
# aarch64-linux-gnu-* / arm-linux-gnueabi-* only exist in the toolchain,
# so they resolve to it regardless of order.
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$TC/bin:$ROOT/scripts/bin"
export LD_LIBRARY_PATH="$TC/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export KBUILD_BUILD_USER=Eureka
export KBUILD_BUILD_HOST=Eureka.org
export PLATFORM_VERSION=11
export ANDROID_MAJOR_VERSION=r

DTS=arch/arm64/boot/dts/exynos/dtb/exynos7885.dts
MALI=arch/arm64/boot/dts/exynos/dtb/exynos7885-mali_common.dtsi

# Replace the Nth line matching 'prop' in file $1 with the indented value.
# $1=file $2=prop $3=value $4=n(th match) $5=leading tabs
set_dt_prop() {
        local ln
        ln=$(grep -n "$2" "$1" | cut -d: -f1 | sed -n "$4p")
        if [ -z "$ln" ]; then
                echo "DTB setup: property '$2' not found in $1" >&2
                exit 1
        fi
        sed -i "$((ln))s|.*|$5$2 = <$3>;|" "$1"
}

dtb_variant() {
        # DTB 5 "Stability V2" + AOSP Q/R/S (New) + SELinux enforcing,
        # identical to build.sh's own DTB_GENERATOR parameters:
        #   little (cluster0): min 546000  max 1690000  boot-QoS 1586000
        #   big   (cluster1): min 520000  max 2080000  boot-QoS 2080000
        #   GPU: max 1300000, highspeed 1200000
        #   sel_boot_state = <0> (enforcing), eureka_kernel_variant = <2> (AOSP Q/R/S)
        cp -f "$DTS" "$DTS.bak"
        cp -f "$MALI" "$MALI.bak"
        set_dt_prop "$DTS"  sel_boot_state          0        1 "$(printf '\t\t')"
        set_dt_prop "$DTS"  eureka_kernel_variant    2        1 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_min-freq         546000   1 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_max-freq        1690000   1 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_pm_qos-booting  1586000   1 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_min-freq         520000   2 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_max-freq        2080000   2 "$(printf '\t\t\t')"
        set_dt_prop "$DTS"  eureka_pm_qos-booting  2080000   2 "$(printf '\t\t\t')"
        set_dt_prop "$MALI" eureka_gpu_max_clock   1300000   1 "$(printf '\t\t')"
        set_dt_prop "$MALI" eureka_gpu_highspeed_clock 1200000 1 "$(printf '\t\t')"
}

dtb_restore() {
        if [ -e "$DTS.bak" ]; then mv -f "$DTS.bak" "$DTS"; fi
        if [ -e "$MALI.bak" ]; then mv -f "$MALI.bak" "$MALI"; fi
}
trap dtb_restore EXIT

do_config() {
        echo ">>> config: $DEFCONFIG + fragments ($FRAGMENTS)"
        rm -rf out
        rm -f .config
        make O=out ARCH=arm64 ANDROID_MAJOR_VERSION=$ANDROID_MAJOR_VERSION $DEFCONFIG
        # One invocation, fragments in order, later fragments win; KCONFIG_CONFIG
        # pins the output to out/.config (default would be ./.config in cwd).
        KCONFIG_CONFIG="$ROOT/out/.config" \
                scripts/kconfig/merge_config.sh -m -r out/.config \
                arch/arm64/configs/oneui.config \
                arch/arm64/configs/oneui2.config \
                arch/arm64/configs/a10fix.config \
                arch/arm64/configs/r16.config
        rm -f .config .tmp.config.*
        make O=out ARCH=arm64 ANDROID_MAJOR_VERSION=$ANDROID_MAJOR_VERSION olddefconfig
        # Mirror the committed arch-generated header wrappers into the objtree.
        # This tree's asm-generic pass silently generates NOTHING under O= builds
        # (the wrap submake inherits neither SRCARCH nor a resolvable include
        # path), so out/arch/arm64/include/generated/asm stays empty and
        # kernel/bounds.s dies on <asm/types.h>. The wrappers are committed at
        # arch/arm64/include/generated (that is why in-tree builds work); copy
        # them into out/ for the out-of-tree build.
        mkdir -p out/arch/arm64/include/generated
        cp -a arch/arm64/include/generated/asm  out/arch/arm64/include/generated/
        cp -a arch/arm64/include/generated/uapi out/arch/arm64/include/generated/
        bash scripts/verify_config.sh out/.config
        echo ">>> config OK ($(grep -c '^CONFIG_' out/.config) symbols)"
}

do_dtb() {
        echo ">>> dtb.img (DTB 5 Stability V2 / AOSP QRS variant / enforcing)"
        dtb_variant
        make O=out ARCH=arm64 \
                ANDROID_MAJOR_VERSION=$ANDROID_MAJOR_VERSION \
                CC=clang \
                CLANG_TRIPLE=aarch64-linux-gnu- \
                CROSS_COMPILE=aarch64-linux-gnu- \
                CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
                dtb.img
        dtb_restore
        cp -f out/arch/arm64/boot/dtb.img kernel_zip/anykernel/dtb.img
        cp -f kernel_zip/dtbo/a10/dtbo.img kernel_zip/anykernel/dtbo.img
        echo ">>> dtb.img + dtbo.img staged in kernel_zip/anykernel/"
}

do_image() {
        echo ">>> Image (Proton clang, ThinLTO), -j$JOBS"
        make -j"$JOBS" O=out \
                ARCH=arm64 \
                ANDROID_MAJOR_VERSION=$ANDROID_MAJOR_VERSION \
                LLVM_DIS=llvm-dis AR=llvm-ar NM=llvm-nm LD=ld.lld \
                OBJDUMP=llvm-objdump STRIP=llvm-strip \
                CC=clang \
                CLANG_TRIPLE=aarch64-linux-gnu- \
                CROSS_COMPILE=aarch64-linux-gnu- \
                CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
                Image
        cp -f out/arch/arm64/boot/Image kernel_zip/anykernel/Image
        echo ">>> Image staged: $(stat -c%s out/arch/arm64/boot/Image) bytes"
        echo ">>> banner: $(cat out/include/generated/compile.h | grep LINUX_COMPILE_VERSION 2>/dev/null || true)"
        (echo "Linux version $(make -s O=out ARCH=arm64 kernelrelease 2>/dev/null | tail -1)")
}

case "${1:-all}" in
        config) do_config ;;
        dtb)    do_dtb ;;
        image)  do_image ;;
        all)    do_config; do_dtb; do_image ;;
        *) echo "usage: $0 [config|dtb|image|all]"; exit 1 ;;
esac
