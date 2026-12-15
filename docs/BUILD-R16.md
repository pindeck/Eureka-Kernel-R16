# Eureka Kernel R16 — build report

Target: Samsung Galaxy A10 (SM-A105x, Exynos 7885)
Repo: https://github.com/pindeck/Eureka-Kernel-R16 (private, branch **R16**)
Base: `Eureka-Kernel R15-Next @ 27f27909` (Linux 4.4.302-p6) — same proven
base as the R15/R15X series. Release string **`4.4.302-p6-Eureka_R16`**
(from the branch name via setlocalversion).

R16 = the 9-patch performance/battery **backport series** + every **kernel
bug fix from BUILD-NOTES.md**, compiled for the A10 with the R15X-series
tuning profile, rooted with **APatch** (KernelSU/SUSFS fully removed).

## 1. What went into the repo (21 commits)

Base (pristine 27f27909) → 9 backport commits (KSU/SUSFS removal, TCP BBR
4.9, zstd 1.5.2, lz4 4.19, PSI, arm64 qspinlock+qrwlock, rwsem wake_q,
defconfig enablement, gitignore) → 8 R16 commits:

| Commit | Fix / change |
|---|---|
| 8b423741 | camera: `ONEUI3_FIMC_IS2_CAMERA_HEADER` default n (E1 — A10 camera on AOSP QRS) |
| 7f2857b6 | wakelock: restore missing GC call after `do_gc:` (E3 build break) |
| 70d40d1f | ring_buffer: drop bogus `cpu_buffer->free_page` free (E4) |
| 3a4402bd | KernelSU leftovers scrubbed (drivers/Makefile obj line, full-config stubs) |
| 4cba5d13 | writeback interval default 15 s (battery) |
| f153a9f3 | Boeffla blocker: NETLINK wakelock on the default block list |
| 6126b283 | Kconfig: `DEFAULT_BBR` choice entry (BBR can be the boot default) |
| da18ee98 + 84a73ee3 + f439e8c7 + 3c6a5516 | a10fix/r16 fragments, build+verify scripts + bc shim, APatch tooling + packaging, docs/tuning |

`a10fix.config` (merged after oneui/oneui2): FRONTSWAP/ZSWAP/ZPOOL/
BLK_CGROUP/CFQ_GROUP_IOSCHED/BLK_DEV_THROTTLING/SAMSUNG_LMKD_DEBUG off
(the A1 dex2oat/install-hang fix) + KALLSYMS_ALL/DEBUG_KERNEL for APatch.
`r16.config`: HZ 300, schedutil + SCHED_TUNE, anxiety I/O, BBR + fq
defaults, crypto CE, WireGuard, sdFAT/NTFS, HID gamepads, PSI, SCHEDSTATS off.

## 2. Build & verification record

- Toolchain: **Proton clang 13.0.0 (llvm b4fd512c…)** — banner-exact match
  with the R15X-series compiler. PATH ordering fixed (system first; Proton's
  cross `ld` cannot link host tools against RELR-reloc glibc).
- Flow: `TC=… bash scripts/build_a10.sh all` — defconfig → 4 fragments →
  olddefconfig → **verify_config.sh: ALL CHECKS PASSED (1589 symbols)** →
  dtb.img → Image. Host `bc` provided by the self-contained python shim
  (HZ 300 timeconst). The tree's broken-under-`O=` asm-generic pass is
  worked around (committed wrappers mirrored into out/).
- **Clean Image: 30,497,888 bytes. Zero errors, one pre-existing Samsung
  touch-driver warning.** Banner: `Linux version 4.4.302-p6-Eureka_R16
  (Eureka@Eureka.org) (Proton clang version 13.0.0 ) #1 SMP PREEMPT
  Tue Dec 15 10:30:34 UTC 2026`.
- kallsyms: **98,207 symbols** (KALLSYMS_ALL working — APatch requirement).
  `__arch_copy_to_user` present (T) — the target of the kpimg fix.
- Backport symbols confirmed in System.map: 15 BBR functions, 24 psi_*,
  qspinlock/qrwlock, win_minmax/tcp_rate, zstd_compress_cctx.
- **dtb.img decompile-verified**: little 546000/1690000 + boot-QoS 1586000,
  big 520000/2080000 + boot-QoS 2080000, GPU max 1300000 / highspeed
  1200000, `eureka_kernel_variant = <2>` (AOSP Q/R/S), `sel_boot_state = <0>`
  (enforcing) — DTB 5 "Stability V2" exactly.
- dtbo.img: maintainers' prebuilt (`kernel_zip/dtbo/a10/`).

## 3. APatch

- kpimg rebuilt from vendored KernelPatch 0.13.9 source with the
  `compat_copy_to_user` EFAULT fix (calls arm64's raw
  `__arch_copy_to_user`; old chain kept as fallback) — diff archived as
  `patches/0010-kpimg-0.13.9-fix-compat_copy_to_user-EFAULT-on-4.4.patch`.
- Built with GCC 13.3 (Bootlin) after adding `-fno-stack-protector
  -fno-pie -fno-pic` (linux-targeted toolchain defaults) —
  **296,304 bytes, byte-size-identical to the R15.5 EFAULTfix kpimg**,
  compile-time string pinned via SOURCE_DATE_EPOCH to
  **`13:19:33 Oct 10 2026`** = APatch manager 11282's embedded kpimg
  (its version check passes, no nag).
- Official `kptools-linux` 0.13.9 (1,608,304 B). Patch result verified:
  `patched=true, version=0xd09, compile_time=13:19:33 Oct 10 2026,
  superkey=EurekaA10APatch`; round-trip `-u` reproduces the clean Image
  **byte-for-byte** (sha256 `3164ae06…cc28` both sides). Patched Image
  30,795,248 bytes.

## 4. Deliverables

**R16.1 SysDTB repack (current)** — first flash report: device froze at
the Samsung logo (no bootloop). Cause: the R16 v1 zip flashed its own
`dtb.img`/`dtbo.img` (AOSP-QRS variant + DTB5 clocks) over the dtb/dtbo
partitions, which didn't match that device's ROM. Fix: **the zip now
ships only the kernel Image — dtb/dtbo partitions are never touched**;
the kernel keeps using whatever the ROM already has (missing Eureka DT
nodes degrade gracefully: audio codec defaults to OneUI 2 behavior,
cpufreq falls back to the stock OPP tables). Rebuild with
`scripts/package_zips.sh` (set `WITH_DTB=1` for the old full variant).

| File | SHA-256 |
|---|---|
| `Eureka_R16_A10_SysDTB_Enforcing_APatch.zip` | `825888012c524579ed4bef7f6393c3f6b7d53f2e18b2e107abdee9c116da1198` |
| `Eureka_R16_A10_SysDTB_Enforcing_NoRoot.zip` | `ed1be51dec39daac4ed8f20ef76c5ee10d9de68b7992257aa92bca5bdc90e3e2` |
| `APatch_11282_manager.apk` | (6,716,426 B — the exact 11282 release APK) |
| `R16_tuning.sh` / `R16_qol.sh` | runtime profile switcher / QOL helpers |
| `raw_artifacts/Image.R16.clean` | 30,497,888 B (unchanged — same kernel as v1) |
| `raw_artifacts/Image.R16.APatch` | 30,795,248 B (unchanged — same kernel as v1) |
| `raw_artifacts/kpimg-0.13.9-EFAULTfix` | 296,304 B |

The kernel Image itself is byte-identical to the v1 build — only the
installer payload changed (no dtb/dtbo, `anykernel.sh` without
`flash_dtb`/`flash_dtbo`). If your dtb/dtbo partitions were already
overwritten by the v1 zip, restore them from your ROM/firmware (e.g.
Odin re-flash of the dtb/dtbo files) before flashing the SysDTB zip.

**R16.2-Diag (current)** — second flash report: still frozen at the
Samsung logo even with the dtb/dtbo partitions untouched. That leaves
the kernel itself. The three early-boot-risk backports are now reverted
on branch `R16-diag`:

- arm64 queued spinlocks + queued rwlocks (4.19) -> stock 4.4 ticket locks
- rwsem wake_q (4.14) -> stock Samsung 4.4 rwsem-xadd
- PSI (4.20/5.4) -> removed

Everything else is identical to R16 (BBR, zstd 1.5.2, lz4, WireGuard,
zswap-off fix, camera fix, HZ 300 / schedutil / anxiety profile).
Verified in the built System.map: 0 qspinlock/psi symbols, BBR (20) and
zstd (71) symbols present. `uname -r` shows
`4.4.302-p6-Eureka_R16-diag` — that string confirms you booted the
diagnostic kernel. Also note: the sandbox that built R16 was recycled
and its Proton clang lost the clang-builtin `std*` headers; they were
restored from the host GCC resource dir before this build (compile
round-trip verified), which is worth knowing when reproducing.

| File | SHA-256 |
|---|---|
| `Eureka_R16.2-Diag_A10_SysDTB_Enforcing_APatch.zip` | `1852aad3d714e57879f3a8b53bdadfe0349cf17c298c613ae8e25ea21ea6f975` |
| `Eureka_R16.2-Diag_A10_SysDTB_Enforcing_NoRoot.zip` | `4198e89b6538738bee423796672b0be315dc08eee38b18ff5af3082ce8393398` |

**How to use the diagnostic** (test in this order):

1. Restore your ROM's dtb/dtbo partitions (Odin re-flash) — this is a
   precondition, the R16-v1 zip overwrote them.
2. Flash `Eureka_R16.2-Diag_..._NoRoot.zip` — clean kernel, no APatch.
   - Boots -> the culprit is the kpimg (APatch patch). Flash the
     R16.2-Diag APatch zip to confirm, then we fix kpimg.
   - Hangs -> flash R16 SysDTB **NoRoot** (full backports, no kpimg)
     for comparison; if that hangs too, the bug is in the backports
     and R16.2 boots; if R16 NoRoot boots but R16.2 hangs, something
     about the revert itself — report back.
3. If R16.2-Diag APatch boots but R16 APatch hangs, the culprit is one
   of the three reverted backports — add them back one at a time.

## 5. Flashing

1. (Only if you flashed the broken R16 v1 zip) Restore your ROM's
   dtb/dtbo partitions first — Odin-flash the stock `dtb.img`/
   `dtbo.img` from your current firmware, or reflash your ROM. The
   SysDTB zip does NOT repair them; it just stops overwriting them.
2. In TWRP/OrangeFox flash `Eureka_R16_A10_SysDTB_Enforcing_APatch.zip`
   (the installer prints the SuperKey). Only boot is written — dtb and
   dtbo partitions are left exactly as they are.
3. Boot — `uname -r` → `4.4.302-p6-Eureka_R16`.
4. Install `APatch_11282_manager.apk` (11282 or newer), enter SuperKey
   `EurekaA10APatch` → root is live. Superuser list and su path work
   (the EFAULT fix); no "update KernelPatch" nag.
5. Modules: install a metamodule (meta-overlayfs / meta-magic_mount) from
   the manager first, then APModules mount normally. KPM is GKI-only —
   does not work on 4.4.
6. NoRoot zip = same kernel, unpatched (unroot / rollback).
7. Optional: `su -c 'sh R16_tuning.sh performance'` (balanced is the
   compiled-in default); BBR is runtime-revertible via
   `sysctl -w net.ipv4.tcp_congestion_control=cubic`.

## 6. Testing checklist (first boot on the device)

1. Boot to system (zswap/frontswap removal should also fix any install
   hangs from the R15.2-era report).
2. Camera on your AOSP Q/R/S ROM.
3. `cat /proc/pressure/cpu` (PSI), `cat /sys/block/zram0/comp_algorithm`
   (zstd), `sysctl net.ipv4.tcp_congestion_control` (bbr).
4. APatch manager: Superuser tab lists apps; su path editable; no nag.
5. Standby drain overnight (PSI has a small always-on cost; if measurable,
   boot with `psi=0` and re-evaluate).
