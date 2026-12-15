#!/bin/bash
# Verify the final .config of the A10 R16 build.
# Usage: scripts/verify_config.sh out/.config
# Exits non-zero with a clear list of everything that is wrong.

CONF="${1:?usage: verify_config.sh <.config>}"
fail=0
ok()   { :; }
bad()  { echo "CONFIG FAIL: $*"; fail=1; }

# "must be off": no =y/=m value. Symbols whose dependencies are unmet
# (e.g. ZSWAP under FRONTSWAP=n) disappear from .config entirely instead
# of showing "# ... is not set", so an absent line also passes.
want_y()    { grep -q "^$1=y$"    "$CONF" || bad "$1 must be =y"; }
want_n()    { if grep -q "^$1=[ym]$" "$CONF"; then bad "$1 must be off"; fi; }
want_val()  { grep -q "^$1=\"$2\"$" "$CONF" || bad "$1 must be \"$2\""; }
forbid_y()  { grep -q "^$1=y$"    "$CONF" && bad "$1 must NOT be set"; }

echo "== A10 bug-fix set =="
want_n CONFIG_FRONTSWAP
want_n CONFIG_ZSWAP
want_n CONFIG_ZSWAP_ENABLE_WRITEBACK
want_n CONFIG_ZPOOL
want_n CONFIG_BLK_CGROUP
want_n CONFIG_CFQ_GROUP_IOSCHED
want_n CONFIG_BLK_DEV_THROTTLING
want_n CONFIG_SAMSUNG_LMKD_DEBUG

echo "== APatch (KernelPatch) set =="
want_y CONFIG_KALLSYMS
want_y CONFIG_KALLSYMS_ALL
want_y CONFIG_DEBUG_KERNEL

echo "== camera fix =="
want_n CONFIG_ONEUI3_FIMC_IS2_CAMERA_HEADER

echo "== OneUI2/Q-vendor feature set =="
want_y CONFIG_ECRYPT_FS
want_y CONFIG_SDP
want_y CONFIG_DLP
want_y CONFIG_EXT4CRYPT_SDP
want_y CONFIG_NETFILTER_XT_MATCH_QTAGUID
want_y CONFIG_SCSC_WLBTD

echo "== R16 profile =="
want_y CONFIG_HZ_300
want_n CONFIG_HZ_250
want_y CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL
want_n CONFIG_CPU_FREQ_DEFAULT_GOV_INTERACTIVE
want_y CONFIG_SCHED_TUNE
want_val CONFIG_DEFAULT_IOSCHED "anxiety"
want_y CONFIG_IOSCHED_ANXIETY
want_n CONFIG_DEFAULT_CFQ

echo "== network backports =="
want_y CONFIG_TCP_CONG_BBR
want_y CONFIG_DEFAULT_BBR
want_val CONFIG_DEFAULT_TCP_CONG "bbr"
want_y CONFIG_NET_SCH_FQ
want_y CONFIG_DEFAULT_FQ
want_val CONFIG_DEFAULT_NET_SCH "fq"
want_y CONFIG_TCP_CONG_CUBIC

echo "== zram / compression backports =="
want_y CONFIG_ZRAM
want_val CONFIG_ZRAM_DEF_COMP "lz4"
want_y CONFIG_PSI
want_n CONFIG_PSI_DEFAULT_DISABLED

echo "== misc pins =="
want_y CONFIG_WIREGUARD
want_y CONFIG_SDFAT_FS
want_y CONFIG_SDFAT_USE_FOR_EXFAT
# NB: SDFAT_USE_FOR_VFAT is impossible here: it depends on !VFAT_FS and the
# native vfat driver is always compiled in; sdFAT serves exFAT only.
want_y CONFIG_NTFS_FS
want_y CONFIG_HID_SONY
want_y CONFIG_HIDRAW
want_y CONFIG_JOYSTICK_XPAD
want_y CONFIG_ARM64_CRYPTO
want_y CONFIG_CRYPTO_AES_ARM64_CE
want_y CONFIG_CRYPTO_SHA2_ARM64_CE
want_y CONFIG_LTO_CLANG
want_n CONFIG_SCHEDSTATS

echo "== KernelSU must be gone =="
if grep -q "CONFIG_KSU" "$CONF"; then
        bad "CONFIG_KSU* still present in .config"
fi

if [ "$fail" = 0 ]; then
        echo "ALL CONFIG CHECKS PASSED"
else
        echo "CONFIG VERIFICATION FAILED — see above"
        exit 1
fi
