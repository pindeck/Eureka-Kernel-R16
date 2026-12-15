# Eureka Kernel R15-Next — build report

Target: Samsung Galaxy A10 (SM-A105, exynos7884B/7885, `exynos7885-a10_defconfig`)
Requested build options: **DTB 5 – Stability V2**, **AOSP Q/R/S (New)**, **SELinux Enforcing**

**Current deliverable (R15X.1)** — the series continues under **R15X**:
the R15X kernel plus every item of the uploaded QOL reference
(`Eureka A10 Kernel Extra Tweaks And Qol.txt`) — kernel release string
**`4.4.302-p6-Eureka_R15X.1`**. This is the candidate FINAL build: when the
user reports it flawless, it becomes the final.

- `Eureka_R15X.1_A10_QRS_DTB5-StabilityV2_Enforcing_APatch.zip` — optimized
  kernel pre-patched with the R15.5 fixed kpimg.
  **THIS is the zip to flash.**
- `Eureka_R15X.1_A10_QRS_DTB5-StabilityV2_Enforcing_NoRoot.zip` — byte-same
  kernel, unpatched (no root; unroot / rollback).
- SuperKey: `EurekaA10APatch` — printed on the recovery screen when flashing
  the _APatch zip.
- Manager: keep **APatch Manager 11282** (bundled `APatch_11282_manager.apk`).
- `R15X_tuning.sh` — runtime profile switcher (battery / balanced /
  performance), the sysfs equivalent of the first reference's section 4B.
- `Eureka_QOL.sh` — NEW runtime QOL enabler for the second reference
  (schedtune boost, cpuset pinning, charging bypass, ESOUND/EKCAL/bl_tuning
  helpers, status view).

R15X (first optimized build) and R15.5 are kept as immediate rollback;
see PART R1 below for what changed in R15X.1 and why, PART R0 for R15X.
R15.4/R15.5 diagnosis history: Part A0.

---

# PART R1 — R15X.1: the QOL reference applied (candidate final)

## R1.1 Source

User request: "Before the final build can you also apply all of these based
on the new .txt that i just give you, when its flawless its gonna be final"
— reference file `Eureka A10 Kernel Extra Tweaks And Qol.txt`, sections
1-6. Base: the proven R15X tree (R15-Next @ 27f27909 + camera fix + install
fix + APatch fix + R15X optimizations). The sandbox recycled again (kernel
source lost Makefile/crypto/Documentation, toolchain gone): recovered per
the R0.1 recipe — fresh R15-Next @ 27f27909, fix patches re-applied
(upstream had since adopted the camera/Kconfig fix; byte-identity with the
session state verified file-by-file), a10fix/r15x fragments restored, Proton
clang 13.0.0 re-cloned (banner-exact: llvm b4fd512c).

## R1.2 The big item: TCP BBR + fq (reference 1C/4 — full port)

`net/ipv4/tcp_bbr.c` did not exist in this 4.4 tree. Ported the upstream
4.9 series (torvalds/linux), applied as byte-exact scripts:

- `scripts/apply_bbr.py` — b9f64820 (rate sampling, tcp_rate.c) +
  d7722e85 (app-limited) + eb8329e0 (TCP_INFO delivery rate export) +
  0f8782ea (tcp_bbr.c) + the pre-series artifacts (tx struct in
  tcp_skb_cb, tcp_rate_skb_sent hook) + the RACK-era tp->lost counter
  (tcp_sum_lost). All rate-sampling code gated on hidden `CONFIG_TCP_RATE`
  (default y iff !MPTCP — the MPTCP dss[] cb region and the tx struct
  cannot coexist; CONFIG_MPTCP is off in this build).
- `scripts/apply_bbr2.py` — the ops prerequisite (v4.9 pre-BBR base):
  `cong_control`/`sndbuf_expand`/`tso_segs_goal` ops hooks, exported
  3-param `tcp_tso_autosize`, `ICSK_CA_PRIV_SIZE` 8→11 u64 (struct bbr
  needs 88 bytes, 4.4 gave 64), and `struct skb_mstamp`
  `__attribute__((packed, aligned(4)))` — without the packed+aligned the
  u64 members force tcp_skb_cb to 48 bytes and fail the 4.4.y stable
  `sock_skb_cb_check_size` (budget = 48 - 4 for sock_skb_cb.dropcount);
  with it sizeof(tcp_skb_cb) = 44 = the budget exactly. ARCHIVED as
  download/patches/0006, 0007, 0008, 0009.
- New files: net/ipv4/tcp_rate.c (186 L), net/ipv4/tcp_bbr.c (897 L,
  byte-identical to v4.9), include/linux/win_minmax.h + lib/win_minmax.c
  (v4.9 verbatim), lib-$(CONFIG_TCP_CONG_BBR) += win_minmax.o.
- Defaults: `CONFIG_TCP_CONG_BBR=y`, `CONFIG_DEFAULT_BBR=y` →
  `CONFIG_DEFAULT_TCP_CONG="bbr"`; `CONFIG_NET_SCH_FQ=y` +
  `CONFIG_DEFAULT_FQ=y` → `CONFIG_DEFAULT_NET_SCH="fq"` (BBR's required
  pacing scheduler). cubic/fq_codel stay compiled in (runtime switchable).

## R1.3 Compile-time items (fragment `arch/arm64/configs/r15x2.config`)

| Reference item | Result |
|---|---|
| 1A ARM64 crypto CE | already =y (ARM64_CRYPTO, AES_CE_BLK, SHA2_CE) — pinned |
| 1A power-efficient wq | tree defaults `wq_power_efficient = true` (no Kconfig symbol) — verified |
| 1A NO_HZ_IDLE | pinned =y |
| 1A strip accounting | `CONFIG_SCHEDSTATS` off; LATENCYTOP / CPU_FREQ_STAT_DETAILS already off |
| 1C writeback 15 s | `dirty_writeback_interval = 15 * 100` (mm/page-writeback.c) |
| 1C dirty_expire 3000 | already 30*100 — verified |
| 1C vfs_cache_pressure 60 | already 50 (better) — kept |
| 1C watermark_scale_factor 50 | sysctl absent in this 4.4 tree — skipped (risky mm backport) |
| 1D Boeffla blocker | driver =y; default list (Eureka's) + **NETLINK** added |
| 1D use_spi_crc N | already default 0 — verified |
| 6 WireGuard | in-tree (drivers/net/wireguard), pinned =y |
| 6 sdFAT/exFAT/NTFS | SDFAT_FS =y (exFAT+vfat), NTFS =y |
| 6 HID gamepads | HID_SONY / HID_PLAYSTATION / HIDRAW / JOYSTICK_XPAD(+FF/LEDS) =y |
| 6 BT gamepads | N/A — A10 BT is Samsung SCSC (CONFIG_SCSC_BT=y, SCSC_BT_BLUEZ=n); BlueZ stack deliberately off |
| 1A LD_DEAD_CODE_DATA_ELIMINATION | HAVE_ selected, some KEEP() backported — deliberately NOT enabled (boot risk without device testing) |

## R1.4 Verified as already present (no change needed)

1.2A charging (DTB `siop_input_limit_current = <1200>`), charging bypass
sysfs (`batt_slate_mode` + `store_mode` in drivers/battery_v2), DT2W
(sec_ts AOD double-tap gesture + proximity), ESOUND
(sound/soc/codecs/eureka_sound_control.c — headphone_gain sysfs), EKCAL
(dpu_7885 mdnie_control.c reg_intercept engine), dd_backlight bl_tuning
floor, non-blocking entropy (getrandom syscall, 4.4.302 backports), touch
driver quiet (1 pr_info outside probe), fimc-is2 quiet (19 one-shot prints,
none per-frame; camera fix untouched), audit off. Runtime knobs delivered
as `Eureka_QOL.sh` (schedtune top-app boost 5 + prefer_idle, cpuset
background→0-3 / system-background→0-2, charging bypass helpers,
ESOUND/EKCAL/bl_tuning examples, status view). Haptic duty cycle: N/A —
A10 uses the SEC DC-motor driver (LDO on/off, no PWM duty path).

## R1.5 Build & verification record

- Build: `bash scripts/build_eureka_r15x.sh config|dtb|image` (fragments:
  oneui → oneui2 → a10fix → r15x → r15x2; verifier extended with BBR/FQ/
  WireGuard/sdFAT/NO_HZ_IDLE/crypto/Boeffla/HID + SCHEDSTATS-off).
  Git branch `R15X.1` → release string via setlocalversion.
- Clean Image: **30,317,152 bytes** (R15X: 30,301,024 — +16 KB for
  rate-sampling + BBR), banner `Linux version 4.4.302-p6-Eureka_R15X.1
  (Eureka@Eureka.org) (Proton clang version 13.0.0 )`. Zero warnings.
- dtb.img byte-identical to R15X (DTB 5 untouched). dtbo = prebuilt as before.
- Patched with the **same fixed kpimg** (`kpimg-0.13.9-EFAULTfix`, compile
  string `13:19:33 Oct 10 2026` = manager 11282's): `kptools-linux -l` →
  `patched=true, version=0xd09, superkey=EurekaA10APatch`.
- Round-trip `kptools-linux -u` reproduces the clean Image byte-for-byte
  (sha256 `3c9499ff…160d6` both sides). Patched Image 30,615,024 bytes.

| File | MD5 | SHA-256 |
|---|---|---|
| `Eureka_R15X.1_…_APatch.zip` | `700d7ae957715e7c80db2a9ddf160d59` | `bbeb5ec94cc889639d9a5032af222cad299eeb921d2c4e6e677828d590dfd475` |
| `Eureka_R15X.1_…_NoRoot.zip` | `ebcf2445cc9fec4aafa8a4a3e823297a` | `27b9ccd9536382120940fc90f81e14a3ee547a5bdc2a9747fd76919fb104dcde` |

## R1.6 Rollback

- If R15X.1 misbehaves: flash `Eureka_R15X_…_APatch.zip` (proven R15X), or
  `Eureka_R15.5_…_APatch.zip`, or the R15.2 emergency rollback zip. BBR is
  runtime-revertable without reflashing:
  `sysctl -w net.ipv4.tcp_congestion_control=cubic`.

---

# PART R0 — R15X: performance & battery optimizations + series rename

## R0.1 Source

User request: "make it optimized performance and also improve battery life
for this kernel based on that .txt reference, also instead of R15.x rename
into (R15X)". The reference file's section 4 ("PERFORMANCE & BATTERY LIFE
OPTIMIZATIONS FOR THIS MIXED KERNEL") was applied to the proven R15.5 base:
DTB 5 – Stability V2, AOSP Q/R/S (New), Enforcing, camera fix, install fix,
APatch fix — all kept byte-identical in behavior.

The sandbox had recycled the build tree (the kernel source had lost Makefile,
init/, mm/, include/ etc. and the toolchain was gone), so R15X was built from
scratch: fresh clone of `R15-Next` @ **27f27909** (the exact base commit of
R15.1-R15.5), fix patches 0001/0002/0003 re-applied, the surviving newer
`a10fix.config` (KALLSYMS_ALL set) re-copied, Proton Clang re-downloaded
(kdrag0n/proton-clang master @ 9fb011b — banner-exact match: "Proton clang
version 13.0.0", llvm b4fd512c, the same compiler that built R15.4/R15.5).
A tree-vs-tree diff against the surviving files confirmed the reconstructed
tree matches the session state exactly (only differences: one cosmetic blank
line in drivers/input/input.c, CONFIG_KSU lines stripped from the
`configs/full/*` defconfigs, and a stale config snapshot).

## R0.2 Compile-time optimizations (reference section 4A)

| Item | Before (R15.5) | R15X | Why |
|---|---|---|---|
| Timer frequency | `CONFIG_HZ=250` | **`CONFIG_HZ=300`** | Eureka R12+ default: balanced touch/scroll responsiveness per wakeup battery drain |
| Default CPU governor | interactive | **schedutil** | EAS/EMS pairing: engages the energy-aware "most energy-efficient group that can fit the task" placement in `fair.c` (gated on SCHEDUTIL) + `CONFIG_SCHED_TUNE=y`, pairs with DTB 5 Stability V2, avoids unnecessary big-core spikes; interactive stays compiled for ROM-init compatibility |
| Default I/O scheduler | cfq | **anxiety** | reference recommends Anxiety for both battery-first and balanced daily; eMMC friendly; all schedulers stay compiled |
| Release string | `4.4.302-p6-Eureka_R15-Next` | **`4.4.302-p6-Eureka_R15X`** | user-requested rename (branch `R15X` + upstream `localversion` "-Eureka" mechanism) |

Implemented via the 4th config fragment `arch/arm64/configs/r15x.config`
(merged after oneui/oneui2/a10fix; documented inside the fragment).

## R0.3 Reference items verified as ALREADY optimal (no change)

- `CONFIG_KSM` is **not set** (no samepage-merge background CPU/battery waste).
- `CONFIG_ZRAM=y` with **lz4** (`CONFIG_ZRAM_DEF_COMP="lz4"`), `CONFIG_SWAP=y`.
- **vm.swappiness default = 100** (`mm/vmscan.c: int vm_swappiness = 100;`)
  and **vm.page-cluster default = 0** (`mm/swap.c: "Tweak for Android
  devices using zram"`) — the reference's balanced zram values are the
  compiled-in defaults already.
- In-kernel LMK (`CONFIG_ANDROID_LOW_MEMORY_KILLER=y` + AUTODETECT) — the
  SLMK behavior; userspace lmkd is not needed.
- Clang + ThinLTO (`CONFIG_LTO_CLANG=y`, Proton clang 13.0.0).
- `CONFIG_FTRACE`, `CONFIG_SCHED_DEBUG`, tracing: all off.
  `CONFIG_DEBUG_KERNEL=y` stays **only** as the Kconfig gate for
  `CONFIG_KALLSYMS_ALL=y` (APatch requirement; `init/Kconfig`:
  `KALLSYMS_ALL depends on DEBUG_KERNEL && KALLSYMS`) — DEBUG_KERNEL itself
  adds no debug code, sub-options remain off.
- GPU: Mali r26p0 DDK ships the **adaptive** power policy, and the exynos
  platform driver switches pm_policy to **`coarse_demand` "to save power
  while suspend"** automatically (`gpu_custom_interface.c`), with
  `always_on` by userspace — exactly the Eureka R12+ behavior the reference
  says to keep. `eureka_gpu_highspeed_clock=1200000` (DTB 5) unchanged.
- Idle clock floors NOT raised (DTB 5 Stability V2 little 546 / big 520 MHz
  minimums; reference: "do not raise minimum frequencies").

About the reference's "Choose EMS over HMP": EMS exists upstream as separate
source branches (`Eureka-Clang-EMS` vs `Eureka-Clang-HMP`); R15-Next's own
defconfig is the HMP + sched-tune + energy-model stack, and within this tree
the EAS-style energy-aware placement engages through schedutil as the active
governor — which R15X now sets as the boot default. Switching the whole
source base to the EMS branch would have discarded the proven camera,
install and APatch fixes, so the schedutil pairing is the safe equivalent.

## R0.4 Runtime tuning (reference section 4B) — delivered as `R15X_tuning.sh`

The kernel boots with the balanced profile compiled in; the script
(`su -c 'sh /data/local/tmp/R15X_tuning.sh [battery|balanced|performance]'`)
switches profiles at runtime, equivalent to the EK Manager values:

| Setting | battery | balanced (default) | performance |
|---|---|---|---|
| CPU governor (EK name) | schedutil (PwrUtilX) | schedutil (Blu Schedutil) | interactive (ElectroUtilX family) |
| I/O scheduler | anxiety | anxiety | zen (ZEN v2) |
| read_ahead_kb | 128 | 128 | 128 |
| vm.swappiness | 80 | 100 | 100 |
| vm.page-cluster | 0 | 0 | 0 |
| GPU pm_policy | adaptive | always_on | always_on |

GPU suspend-time coarse_demand is automatic in the driver. ZRAM size stays
ROM-managed (reference 1-1.5 GB; optional resize commands included in the
script comments). EK Manager profiles override the script if installed.

## R0.5 Build & verification record

- Build: `bash scripts/build_eureka_r15x.sh config|dtb|image` (fragments:
  oneui → oneui2 → a10fix → r15x; verifier enforces the whole fix set +
  `CONFIG_HZ_300=y`, `CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y`,
  `CONFIG_DEFAULT_IOSCHED="anxiety"`, and HZ_250/DEFAULT_CFQ/
  CPU_FREQ_DEFAULT_GOV_INTERACTIVE off).
- Clean Image: **30,301,024 bytes** (same size as the proven-booting
  R15.4/R15.5 — same flash envelope), banner `Linux version
  4.4.302-p6-Eureka_R15X (Eureka@Eureka.org) (Proton clang version 13.0.0 )`.
- `dtb.img` rebuilt: **byte-identical** to the R15.4 dtb (no clock changes —
  expected, DTB 5 untouched). dtbo = maintainers' prebuilt as before.
- Patched with the **same fixed kpimg** as R15.5
  (`kpimg-0.13.9-EFAULTfix`, compile-time string `13:19:33 Oct 10 2026` =
  manager 11282's): `kptools-linux -l` → `patched=true, version=0xd09,
  compile_time=13:19:33 Oct 10 2026, superkey=EurekaA10APatch`.
- Round-trip `kptools-linux -u` reproduces the clean Image **byte-for-byte**
  (sha256 `67820af4…42e2` on both sides). Patched Image 30,598,640 bytes.
- Both zips pass `unzip -t`; the marker `tools/apatch_info.txt` (SuperKey)
  exists only inside the _APatch zip.

| File | MD5 | SHA-256 |
|---|---|---|
| `Eureka_R15X_…_APatch.zip` | `081a22bcabd05d6b8a22fd801c8809e0` | `e4440544b675372582bd47a6cf5bc7423259f2472f8337cb003899f23195cd74` |
| `Eureka_R15X_…_NoRoot.zip` | `ff62455cb7f4c3c907ca19423c3727ca` | `ceaa9a4df15312f73241d361e7040327d3b64cf692f09cef946dd4ec7e68d426` |

## R0.6 Rollback

- If R15X misbehaves: flash `Eureka_R15.5_…_APatch.zip` (previous proven
  kernel with all fixes, no R15X optimizations), or the R15.5 NoRoot zip,
  or the R15.2 emergency rollback zip.

---

# PART A0 — R15.5: the bugreport diagnosis and the supercall EFAULT fix

## A0.1 What the user reported on R15.4

Device booted fine, camera/app-install fixes intact, SuperKey accepted,
root grant itself worked — but in the manager: the **su binary field was
blank and uneditable**, the **Superuser list didn't work**, and the manager
**kept asking to update KernelPatch**. The uploaded bugreport
(`APatch_bugreport_2026-12-04_10_54.tar.gz`) pins all three on one cause.

## A0.2 Evidence from the bugreport

- `basic.txt`: Manager `(e8e4651, 11282)`, `KPatch: 0.13.9`, SELinux
  Enforcing — the pairing is exactly what R15.4 shipped, so it is **not** a
  version mismatch.
- `dmesg.txt` — KP is fully alive and functional:
  - all hooks installed (copy_process, do_exit, execve/execveat + compat,
    fstatat/faccessat + compat, getname, panic/rest_init);
  - trusted manager found and refreshed (`me.bmax.apatch uid=10281`);
  - `commit_common_su … to_uid: 0 ok=1` repeatedly — **the manager gets
    root via supercalls** (those return data in registers, no user copy);
  - `hello1158` — version supercall works.
- But every supercall that **copies data back to the app** fails:
  - `[+] KP D allow_uids_cb: compat_copy_to_user error: -14` →
    `nativeSuUids()` gets nothing → **Superuser list blank**;
  - `call_su_get_path()` / `call_su_get_allow_sctx()` use the same helper →
    **su path blank / uneditable**;
  - `call_buildtime()` (SUPERCALL_BUILD_TIME) → the manager's own update
    check (`APatchApp.kt`) compares its APK kpimg's compile time against
    `Version.installedKPTime()` — the read always errored → the result
    never equals the APK's build time → **KERNELPATCH_NEED_UPDATE nag
    forever** (not an actual version mismatch);
  - at boot: `KP redirect rc file copy error: -14` — the same helper failing
    for the init rc-redirect; harmless (falls back to the stock rc) but
    confirms it is kernel-side, not app-side.

## A0.3 Root cause

`compat_copy_to_user` (kpimg `kernel/patch/common/utils.c`) resolves a
copy primitive at boot from a chain: `xt_data_to_user` (needs 6.7+),
`seq_buf_to_user`, `bits_to_user`, `trace_seq_to_user`. On this kernel
(`CONFIG_TRACING=y` but Samsung's tree ships **neither** `seq_buf_to_user
nor `trace_seq_to_user`, and `xt_data_to_user` needs kver > 6.7) the chain
lands on **evdev's static `bits_to_user`** (kallsyms: `t bits_to_user`,
neighbors = evdev_*). Its `copy_to_user(p, bits, len)` inline — on this
2018-backported uaccess stack (`access_ok`/`__range_ok` via
`current_thread_info()->addr_limit` + `__uaccess_mask_ptr` +
`CONFIG_HARDENED_USERCOPY` `check_object_size`) — returns EFAULT in the KP
syscall-hook context, so **every kernel→user data return fails**. Reads
from user (`strncpy_from_user`, no access_ok) keep working — which is why
SuperKey auth, grant/revoke and su itself all worked. Upstream kernels
usually have `seq_buf_to_user` (4.6+) so upstream never sees this path;
this Samsung 4.4.302 exynos7885 tree is the unlucky combination.

## A0.4 The fix (kpimg-only, kernel unchanged)

Two small changes to the KernelPatch 0.13.9 source (kept in
`KernelPatch/`, diff vs pristine in
`patches/0004-R15.5-kpimg-fix-compat_copy_to_user-EFAULT-on-4.4.patch`):

1. `kernel/patch/ksyms/libs.c` — resolve one more kernel symbol:
   `__arch_copy_to_user` (exported `T` in this kernel's kallsyms, and on
   every arm64 kernel).
2. `kernel/patch/common/utils.c` — `compat_copy_to_user` now calls
   `__arch_copy_to_user` directly: the raw extable-guarded copy primitive
   with **no `access_ok`/`addr_limit` consultation, no `__uaccess_mask_ptr`,
   no hardened-usercopy audit**; returns bytes-not-copied (0 = success),
   translated to `n` / `-EFAULT`. The old chain remains as fallback when
   the symbol is absent.

The kpimg was rebuilt with the ARM GNU 13.2 bare-metal toolchain
(`TARGET_COMPILE=aarch64-none-elf-`, `ANDROID=1`) and — crucially — with
`SOURCE_DATE_EPOCH=1791638373` so that `__TIME__ " " __DATE__` is
**byte-identical to manager 11282's embedded kpimg compile time**,
`13:19:33 Oct 10 2026`. That is the string the manager's update check
compares, so with the read now working AND matching, the
"update KernelPatch" nag is gone.

Verification: `kptools -l` → `patched=true, version=0xd09,
compile_time=13:19:33 Oct 10 2026, superkey=EurekaA10APatch`;
round-trip `-u` reproduces the clean R15.4 kernel **byte-for-byte**
(sha256 `5d515ffd…aefd1` both sides) — the kernel itself is untouched,
only the embedded payload differs (30,301,024 clean → 30,598,640 patched).

What the user should see after flashing R15.5 and entering the SuperKey:
the Superuser tab lists apps again, the Su path field is readable/editable,
and the home screen reports KernelPatch 0.13.9 without an update banner.

---

# PART A — R15.2 → R15.4: fixes + APatch per the process text

## A1. Error E5 — APPS STUCK AT "INSTALLING" (sideload and Play Store)

Symptom: the APK downloads fine, then the PackageInstaller stays on
"Installing…" forever (both for sideloaded APKs and Play Store installs).

### Root cause

The R15-Next kernel configuration enables the **frontswap / zswap** stack,
and this 4.4 tree's `mm/zswap.c` ships **`static bool zswap_enabled = 1;`**
(zswap is enabled *by default* — verified at `mm/zswap.c:96`). With
`CONFIG_ZSWAP=y` + `CONFIG_FRONTSWAP=y` + `CONFIG_ZSWAP_ENABLE_WRITEBACK=y`:

1. zswap registers as a frontswap backend and **intercepts every page that
   the kernel swaps out** (`zswap_frontswap_store()`, before the page ever
   reaches zram).
2. Compressed pages are held in an **in-RAM pool capped at 20% of total RAM**
   (`zswap_max_pool_percent = 20` → ~400 MB on the A10's 2 GB).
3. When the pool is full, the store path runs **`zswap_shrink()` synchronously
   in reclaim context**: entries are decompressed, put back into the swap
   cache and re-written into the swap device — which on Android is **zram
   itself**, i.e. a decompress→re-compress churn loop, executed from
   `kswapd`/direct reclaim of whatever task is allocating.
4. If shrink fails, the entry is rejected (`-ENOMEM`) and the page bounces
   between the pool, the swap cache and zram under continuous memory
   pressure.

**Why installs specifically:** `dex2oat` (spawned by `installd` for *every*
install — sideload or Play Store) is by far the largest single allocator and
swap user on the device (hundreds of MB of AOT compilation work on a 2 GB
phone). It is exactly the workload that drives the pool full and into the
synchronous shrink/writeback path — so the install UI hangs forever while
light usage (boot, UI, camera, downloads) never touches swap hard enough to
notice. R8.0_rom — the kernel that works on this device — has the **whole
frontswap/zswap stack off** (`# CONFIG_FRONTSWAP is not set`, no ZSWAP).
Android devices use zram directly; zswap in front of zram must never be on.

### Fix (R8.0-parity, merged via `arch/arm64/configs/a10fix.config`)

| Config | R15.2 value | R8.0 value |
|---|---|---|
| `CONFIG_FRONTSWAP` | **n** | n |
| `CONFIG_ZSWAP` | **n** (hidden once FRONTSWAP=n) | n (symbol absent) |
| `CONFIG_ZSWAP_ENABLE_WRITEBACK` | **n** | n (absent) |
| `CONFIG_ZPOOL` | **n** | n |
| `CONFIG_BLK_CGROUP` | **n** | n |
| `CONFIG_CFQ_GROUP_IOSCHED` | **n** (plain CFQ kept, default) | n |
| `CONFIG_BLK_DEV_THROTTLING` | **n** | n |
| `CONFIG_SAMSUNG_LMKD_DEBUG` | **n** | n |

The cgroup block-IO layer (`BLK_CGROUP`/`CFQ_GROUP_IOSCHED`/
`BLK_DEV_THROTTLING`, newly enabled in R15-Next) was also turned off to
match the proven R8.0 I/O path — plain CFQ remains the default scheduler
(`CONFIG_DEFAULT_IOSCHED="cfq"` in both).

## A2. KernelSU removed — replaced by APatch (KernelPatch)

Every KernelSU integration point was removed from the tree:

- `KernelSU/` submodule directory, `.gitmodules` entry and the
  `drivers/kernelsu` symlink (so `drivers/Kconfig:243` can no longer break
  defconfig the way it did in the v1 build).
- `drivers/Kconfig` `source "drivers/kernelsu/Kconfig"` and
  `drivers/Makefile` `obj-$(CONFIG_KSU) += kernelsu/`.
- All manual KSU hooks: `fs/exec.c` (`ksu_handle_execveat` in
  `do_execveat_common`), `fs/read_write.c` (`ksu_handle_vfs_read` in
  `vfs_read`), `fs/stat.c` (`ksu_handle_stat` in `vfs_fstatat`),
  `fs/open.c` (`ksu_handle_faccessat` in `sys_faccessat`) and
  `drivers/input/input.c` (`ksu_handle_input_handle_event`). A full-tree
  sweep now reports **zero** `CONFIG_KSU`/`ksu_handle`/`kernelsu`
  references, and the built Image contains no KSU strings.
- `CONFIG_KSU` no longer exists as a Kconfig symbol.

### A2.1 History — why the earlier "built-in" attempts were reverted

- **R15.3 (deleted):** first built-in attempt. The kernel was patched with a
  kpimg/kptools **self-built from the KernelPatch 0.13.9 source tarball**, and
  the kernel still had `CONFIG_KALLSYMS_ALL=n`. Result: flashed fine but the
  device hung at the Samsung splash (user report). With `ALL=n` the kallsyms
  table carries text symbols only; the KP payload needs data symbols too —
  the upstream issue reports (#376, #1684, #551) all point here (this is
  exactly the failure the process text documents in its §2.3).
- **First R15.4 (deleted):** rebuilt the kernel with
  `CONFIG_KALLSYMS_ALL=y` but **kept the self-built kpimg** (296,304 B) and
  the self-built kptools' hash-mode key storage.
- **User direction:** *"revert back all of the APatch process, back to
  square zero, just follow like this process text"* — with the uploaded
  `Eureka-Perf_R2.0_APatch-process-and-results.txt`, a process documented
  end-to-end on **this same device** (SM-A105x, Exynos 7885, 4.4.302).
  Everything from the self-built attempts was deleted; the process text was
  followed step by step (A2.2 below).

### A2.2 The R15.4 rebuild — following the process text step by step

**Step 0 — revert to square zero.** Deleted: the R15.3 zip, the first R15.4
`..._APatch-BuiltIn.zip`, the self-built `kpimg-0.13.9` (296,304 B),
`scripts/apatch_embed.sh`, and every self-built APatch artifact from
`raw_artifacts/`. The R15.2 rollback zip was renamed
`..._APatch.zip` → `..._NoRoot.zip` (it was always unpatched; the old name
now would collide with the genuinely pre-patched R15.4 zip). The kernel source
tree itself was already at square zero (no root code at all since R15.2).

**Step 1 — kernel configuration (process text Phase 3).** The shipped kernel
is the R15.4 build with the exact set the process text requires:
`CONFIG_DEBUG_KERNEL=y` (the Kconfig gate), `CONFIG_KALLSYMS=y`,
`CONFIG_KALLSYMS_ALL=y` — plus every R15.x fix (camera fix, zswap/frontswap
removal, no KernelSU). Effect: kernel Image 27,777,888 → **30,301,024 bytes**
(+2.52 MB of complete kallsyms data; 97,413 symbols). The sandbox recycled
the build tree, so the clean kernel was recovered **byte-exact** from the
previous patched image with the official tool
(`kptools-linux -u` → sha256 `5d515ffd…aefd1`, `patched=false`) — verified
twice by unpatch→sha256 round-trips. A from-scratch rebuild is documented in
A3 (reproduce section).

**Step 2 — official tools (process text Phase 5).** Downloaded from the
KernelPatch 0.13.9 release into `kp/`:

```
kptools-linux   1,608,304 bytes   (host patcher, reports version d09)
kpimg-from-apk    296,336 bytes   (payload — see Step 3)
```

**Step 3 — the payload + manager pairing (process text §2.5, reproduced).**
The process text pins the payload by cross-checking: the kpimg bundled
inside the APatch Manager APK must be byte-identical to the one used for
patching. Today's GitHub release asset `kpimg-android` was rebuilt upstream
(299,312 B, sha256 `80fa2b81…`) and no longer matches the manager, so the
doc-verified payload was taken from the **APatch Manager 11282 release APK**
(`APatch_11282_e8e4651_HEAD-release-signed.apk`, 6,716,426 bytes — the exact
size the process text records):

```
assets/kpimg               296,336 bytes
sha256  eb2e3d16fe69410150efcf6f9425baf8cad9ac0c39f051fc8b40ce57c7143adb
lib/arm64-v8a/libkptools.so   248,016 bytes
```

That sha256 is **exactly the kpimg-android sha256 printed in the process
text** — i.e. the same bytes that were verified end-to-end on this device.
The kernel shipped here is patched with this kpimg, so it pairs byte-exactly
with manager 11282 (the manager APK bundled in `download/` is that same APK;
"11282 or newer" also works — the kpimg protocol version is 0xd09).

**Step 4 — build-time patch (process text Phase 5, verbatim form).**

```
kptools-linux -p --image Image.r15.4.clean \
               --skey EurekaA10APatch \
               --kpimg kp/kpimg-from-apk \
               --out /tmp/Image.r15.4.kpt
```

Result: clean 30,301,024 → patched **30,598,672 bytes**
(+297,648 = kpimg 296,336 + 1,312 bytes of KP header; the process text's
older kptools build wrote a 576-byte header — layout difference only, the
payload and pairing are unchanged). Patch log highlights (full log kept at
`scripts/kptools_patch_r154.log`):

- `linux_banner` and `kallsyms_num_syms` (value 0x17e85) found
  **deterministically** — the KALLSYMS_ALL fix working;
- `kallsyms_addresses`, `kallsyms_token_table/index`, `pid_vnr`
  (verified via `sp_el0` read) all located;
- every KP-required symbol resolved, including the ThinLTO-mangled
  `copy_process.llvm.1737…`, `avc_denied.llvm.1435…`,
  `input_handle_event.llvm.1143…`;
- `memblock_alloc_try_nid` used as map allocator (4.4-era symbol);
- residual notices are informational: `kallsyms_markers` range fallback and
  relocation re-scan retry (recovered internally, per 0.13.9's own 4.x
  fixes), no CFI handler symbols (this 4.4 kernel has no CFI).

**Step 5 — verification (process text Phase 8, all real outputs).**

- `kptools-linux -l` on the patched Image:
  `patched=true, version=0xd09, compile_time=13:19:33 Oct 10 2026,
  config=android,release, arch=arm64, superkey=EurekaA10APatch`
  — that compile time is the process text's own kpimg build time,
  confirming the exact payload.
- `kptools-linux -l` on the clean zip's Image: `patched=false`, same banner.
- **Round-trip:** `kptools-linux -u` on the patched Image reproduces the
  clean kernel **byte-for-byte** (sha256 `5d515ffd…aefd1` on both sides).
- Both zips pass `unzip -t`.
- `tools/apatch_info.txt` (16 bytes: `EurekaA10APatch`) exists **only** in
  the _APatch zip (19 files); the NoRoot zip has 18 files and no marker.
- Checksums:

| File | MD5 | SHA-256 |
|---|---|---|
| `Eureka_R15.4_…_APatch.zip` | `0efbaac2de0745f376d972f1d25e691c` | `c39f91d9769ad19f4fb28a005c7ec45a6d75445244961401f8c3581c130e3890` |
| `Eureka_R15.4_…_NoRoot.zip` | `fbd2f30d0b599775f6be548e00fa3777` | `c52a8b6615edb26b5f2d9607cbb6281040ab5f1c596f362c06750bcabf385df0` |

**Step 6 — installer / user-facing (process text Phase 6).**
`anykernel.sh` now detects the APatch variant by the marker file and prints
on the recovery screen: *"This kernel is PRE-PATCHED with KernelPatch 0.13.9
(APatch)"*, the SuperKey, and the instruction to install the manager.
The `version` file and `tools/changelog.txt` were rewritten for R15.4.

### A2.3 SuperKey storage semantics (verified in the 0.13.9 source)

`kptools -p --skey` in 0.13.9 stores the superkey **in plaintext** in the
image preset (`tools/patch.c:837`), and the payload authenticates a typed key
with a plaintext compare first (`kernel/base/predata.c: auth_superkey()`).
So `kptools -l` showing `root_superkey=000…0` is expected in this mode —
the key the manager types is compared against `superkey=EurekaA10APatch`.
(The earlier self-built kptools had silently used root-key *hash* mode — one
more deviation from the official tool, now gone.) The key can still be
changed later from the APatch manager (`reset_superkey` supercall).

## How to get root with APatch (R15X — nothing to patch)

1. In TWRP/OrangeFox flash
   `Eureka_R15X_A10_QRS_DTB5-StabilityV2_Enforcing_APatch.zip`
   (back up boot/dtb/dtbo first). The installer prints the SuperKey on
   screen.
2. Boot the system. `uname -r` → **`4.4.302-p6-Eureka_R15X`** (banner
   build time `Sat Dec 5 04:59:48 UTC 2026` identifies the R15X build;
   R15.5 was `Fri Dec 4 02:19:54 UTC 2026`).
3. Install the bundled **APatch Manager 11282** (`APatch_11282_manager.apk`)
   — or any 11282-or-newer release.
4. Open APatch, enter SuperKey **`EurekaA10APatch`** → root is active.
5. Grant su to apps from the manager. For modules: install a metamodule
   (meta-overlayfs or meta-magic_mount) from the manager first, then
   APModules mount normally. **KPM does not work on 4.4** (GKI-only) — use
   APModules.
6. Optional: push `R15X_tuning.sh` to the phone and run
   `su -c 'sh /data/local/tmp/R15X_tuning.sh'` (balanced is already the
   compiled-in default; `battery` / `performance` switch profiles).

### Rollback / safety

- To **remove root**: flash the NoRoot zip (same kernel, unpatched).
- Emergency recovery: flash `Eureka_R15.2_…_NoRoot.zip` — the proven
  booting kernel (renamed from its old `…_APatch.zip` name; bytes unchanged,
  kernel was always unpatched).
- Do **not** patch the boot image with the APatch manager on top of the
  _APatch kernel — KernelPatch is already inside the Image (no double
  patching).
- Root does not survive a ROM re-flash (any kernel re-flash replaces boot);
  re-flash the _APatch zip after ROM updates.

## A3. R15.4 build specification

| Item | Value |
|---|---|
| Base branch | `R15-Next` @ 27f27909 (pristine) + R15.1 fix set + R15.2 changes + KALLSYMS_ALL |
| Kernel | 4.4.302-p6, `ANDROID_MAJOR_VERSION=r`, LTO (ThinLTO), Proton Clang 13 |
| Defconfig | `exynos7885-a10_defconfig` |
| Fragments merged | `oneui.config` + `oneui2.config` + `a10fix.config` (fixes + `CONFIG_KALLSYMS_ALL=y` + `CONFIG_DEBUG_KERNEL=y`) |
| SELinux | **Enforcing** — DTB `sel_boot_state = <0>` (verified in compiled dtb) |
| ROM variant | **AOSP Q/R/S (New)** — DTB `eureka_kernel_variant = <2>` (verified) |
| DTB | **DTB 5 "Stability V2"** — little 546–1690 MHz (boot-QoS 1586), big 520–2080 MHz (boot-QoS 2080), GPU highspeed 1200 MHz (verified via dtc decompile) |
| dtbo | Maintainers' prebuilt `dtbo/a10/dtbo.img` (byte-identical to R15.1/R15.2 zips) |
| Kernel release string | `4.4.302-p6-Eureka_R15-Next` (from the repo branch name via `setlocalversion`) |
| Image sizes | clean **30,301,024** / patched **30,598,672** bytes (R15.2 was 27,777,888; +2.52 MB = full kallsyms data table) |
| Root solution | **APatch built-in** — KernelPatch 0.13.9 source + the R15.5 `compat_copy_to_user` fix (A0.4), built with ARM GNU 13.2 bare-metal gcc; patched with release `kptools-linux` (d09) |
| SuperKey | `EurekaA10APatch` (15 chars, letters+digits; plaintext-stored per 0.13.9 `-S`, changeable in manager) |
| Manager | APatch Manager **11282** (bundled `APatch_11282_manager.apk`, 6,716,426 bytes) or newer |
| R15.5 patched Image | **30,598,640** bytes (kpimg 296,304 B; compile-time string fixed to `13:19:33 Oct 10 2026` = manager 11282's, so its version check passes) |

Reproduce: `JOBS=2 bash scripts/build_eureka.sh all` in the kernel tree
(config → fragment merge → verify → dtb.img → Image; the config verifier
enforces the whole fix set incl. `CONFIG_KALLSYMS=y/ALL=y`), then rebuild
the fixed kpimg (`cd KernelPatch/kernel && PATH=<toolchain>/bin:$PATH
TARGET_COMPILE=aarch64-none-elf- ANDROID=1 SOURCE_DATE_EPOCH=1791638373
make`) and `bash scripts/r155_apatch_package.sh` (patch + two-zip
packaging, exactly the flow above). Note for rebuilds from a fresh tarball:
the host needs `bc` — use the shim in `scripts/bin` on `PATH` (`export
PATH=/home/z/my-project/scripts/bin:$PATH`). The shipped kernel binary was
recovered byte-exact via `kptools-linux -u` after the sandbox recycled the
build tree — a from-scratch rebuild reproduces the same Image (same source,
same config; the release string comes from the git branch name).

## A4. Deliverables (R15.5)

- `Eureka_R15.5_A10_QRS_DTB5-StabilityV2_Enforcing_APatch.zip` —
  **flash this for root**: kernel pre-patched with the fixed kpimg
  (KernelPatch 0.13.9 + `__arch_copy_to_user` supercall fix; compile-time
  string = manager 11282's), SuperKey `EurekaA10APatch`, marker file +
  installer SuperKey print. SHA-256
  `e5fc071b95d48217aa6178e9a595c0cd67cb0bddc4e201326cd6b08152fb4a4c`.
- `Eureka_R15.5_A10_QRS_DTB5-StabilityV2_Enforcing_NoRoot.zip` — same
  kernel, unpatched: no-root variant, unroot/rollback. SHA-256
  `30d54a85e4d2a1fbc2fe460cc6b2ab944e050889f1197d1f7009810f012fc730`.
- `APatch_11282_manager.apk` — the manager app (install after flashing,
  enter the SuperKey; 11282-or-newer works).
- `Eureka_R15.2_A10_QRS_DTB5-StabilityV2_Enforcing_NoRoot.zip` —
  proven-booting rollback kernel (renamed; formerly delivered as the
  "manager-patch flow" zip).
- `raw_artifacts/` — `Image_…R15.5-APatch` (30,598,640),
  `kpimg-0.13.9-EFAULTfix` (296,304, sha256 `2ae72a0d…2e15`,
  + `.elf`), `Image_…R15.4-clean` (30,301,024 — the kernel inside all
  R15.4/R15.5 zips), the manager-11282 kpimg `kpimg-android-0.13.9`
  (296,336, `eb2e3d16…3adb`), the R15.2 kernel Image, `dtb.img`, dtbo
  images.
- `patches/0004-R15.5-kpimg-fix-compat_copy_to_user-EFAULT-on-4.4.patch`
  — the exact kpimg source diff vs pristine upstream 0.13.9.
- Superseded (kept for reference): the R15.4 zips (boot fine but carry the
  EFAULT bug); the R15.3 zip and the first R15.4 BuiltIn zip were deleted
  earlier (self-built kpimg — reverted), as were the self-built
  kpimg/kptools artifacts and the 11289 manager APK.

## A5. Flashing checklist / caveats

1. Flash the **full zip**, not just the Image (dtb/dtbo must stay in sync).
2. Camera fix requires `ONEUI3_FIMC_IS2_CAMERA_HEADER=n` — still enforced by
   the build (see Part B).
3. If your ROM's userspace expects `eureka_kernel_variant=<0>`, change one
   line in `arch/arm64/boot/dts/exynos/dtb/exynos7885.dts` and rebuild
   `dtb.img` (see Part B note 2).
4. After flashing the _APatch zip there is **no boot patching**: install the
   bundled `APatch_11282_manager.apk`, enter SuperKey `EurekaA10APatch`,
   root is live. The installer also prints the key on the recovery screen.
5. If the device hangs at the Samsung splash again, **reflash the R15.2
   NoRoot zip** — the device recovers immediately (proven-booting kernel) —
   and report back; the remaining levers are an older KernelPatch tag's
   kpimg or the manager-patch flow (R15.2 + patch boot from the app).
6. If app installs were hanging on the previous build, the zswap fix in
   R15.2+ addresses it; the hang is unrelated to the camera fix and to
   SELinux enforcing.
7. Boot-partition note: the patched kernel is 30.6 MB; the previous
   KALLSYMS_ALL build of the same size already flashed fine (the failure was
   the boot stage, not the flash). If TWRP ever reports a dd-oversize error,
   reflash R15.2 and use the manager-patch flow instead.

---

# PART B — R15.1 (previous): A10 camera fix (kept in R15.2+)

## B1. Errors found and fixed

### E1 — CAMERA REGRESSION (the reason R8.0 works and R9+ does not)
`drivers/media/platform/exynos/Kconfig` shipped `ONEUI3_FIMC_IS2_CAMERA_HEADER`
with **`default y`**. This option adds `enum camera_flip_mode mcsc_flip[MCSC_PORT_MAX]`
and `mcsc_flip_result[MCSC_PORT_MAX]` **inside `struct camera2_stream`**
(`fimc-is-metadata.h`) — the metadata structure the FIMC-IS kernel driver and the
camera HAL exchange **through shared buffers**. Enabling it shifts every field after
`remosaic_rotation` (`reserved[7]`, `timeZone[10][2]`, embedded `shot`).

- R8.0 and older: struct has no `mcsc_flip` → matches the **OneUI 2 / Q-vendor camera
  HAL** used by AOSP Q/R/S ROMs → camera works.
- R9+ : struct grows → **kernel↔HAL metadata ABI mismatch** → camera dead on every
  kernel newer than R8.0 for those ROMs. R15's own AROMA flow only ever *enables*
  this option (build.sh sed to `y` for the OneUI3 choice); nothing ever set it to `n`,
  and the committed default was `y`.

Fixes applied:
- Kconfig `default n` (+ extended help text). OneUI 3 / R-vendor builds must enable it
  explicitly (build.sh option 2 already does).
- `build.sh` OS_MENU option 1 (AOSP Q/R/S) now also pins it to `n` defensively.
- The maintainers' own `oneui2.config` fragment (added Apr 2024 upstream, which
  disables exactly this symbol) is merged in the build flow, and their
  `oneui.config` fragment is merged as well — it restores the Q-vendor feature set
  that R8.0 had and R15's minimal defconfig dropped (`ECRYPT_FS`, `SDP`, `DLP`,
  `EXT4CRYPT_SDP`, `NETFILTER_XT_MATCH_QTAGUID`, `/efs/wifi` mac path, `SCSC_WLBTD`,
  `RADIO_S610_AOSP_FWK=n`, `NETFILTER_XT_MATCH_OWNER=n`).

### E2 — BUILD BLOCKER: defconfig fails outright
`drivers/kernelsu` is a symlink to `../KernelSU/kernel` and `drivers/Kconfig`
sources `drivers/kernelsu/Kconfig`. With the KernelSU submodule uninitialized,
`make exynos7885-a10_defconfig` dies with
`drivers/Kconfig:243: can't open file "drivers/kernelsu/Kconfig"`.
The KernelSU submodule was initialized for v1; **as of R15.2 the whole
KernelSU tree is removed instead** (Part A2), which removes this failure
mode permanently.

### E3 — COMPILE ERROR: kernel/power/wakelock.c:160
`do_gc:` label dangling at the end of `wakelocks_gc()` with no statement after it →
clang: `error: expected statement`. The inline GC call was lost in the backport.
Restored `__wakelocks_gc(NULL);` after the label (matches the upstream android
structure: idle CPU → synchronous GC path; busy CPU → deferred via `schedule_work`).

### E4 — COMPILE ERROR: kernel/trace/ring_buffer.c:1295
`rb_free_cpu_buffer()` ended with `free_page((unsigned long)cpu_buffer->free_page);`
but `struct ring_buffer_per_cpu` has **no `free_page` member** in 4.4. The line came
from a 5.15+ ring-buffer backport merged via `linux-4.4.y-cip-st-rc` without its
struct member; nothing else in the 4.4 tree ever assigns that member.
Removed the stray free — the function now matches upstream 4.4.y / msm-4.4 shape
(`kfree(cpu_buffer)` at the end). This config ships with tracing disabled, so the
file is not compiled into this particular kernel — but any tracing-enabled build
of R15-Next fails without the fix.

### Not-a-bug (checked and left alone)
- `FIMC_IS_V6_20_0` / `USE_DIRECT_IS_CONTROL` / CIS/ACT/FLASH selects resolve to `=y`
  correctly from the defconfig; the whole `fimc-is-v6_20_0` ischain is in the build.
- A10 camera DTBO (`exynos7884B-a10_camera.dtsi`), base DTB camera includes,
  sensors (rear S5K3L6 / front S5K5E9, DW9808 actuator) are byte-identical between
  R8.0 and R15-Next.
- `fimc-is-sec-define.c` VLA→fixed-buffer change (`addr_buf[2]`) matches the const
  `addr_size = 2` — benign.

## B2. v1 notes and caveats (still applicable)

1. The metadata-struct fix targets ROMs whose camera HAL is OneUI2/Q-vendor based
   (all AOSP QRS ROMs for the A10 that work with R8.0). If you flash a ROM that
   uses a genuine OneUI3/R-vendor camera HAL, rebuild with
   `CONFIG_ONEUI3_FIMC_IS2_CAMERA_HEADER=y` (build.sh menu option 2 does exactly this).
2. `eureka_kernel_variant=<2>` follows build.sh's own "AOSP Q/R/S" definition.
3. The `find: arch/arm64/boot/dts/: No such file` message during the Image build is
   a harmless `setlocalversion` probe from `out/`.
4. First flash of the zip wipes the previous kernel's dtb — flash the full zip
   (not only the Image) so dtb/dtbo stay in sync with the kernel.
5. v1 deliverable (superseded): `Eureka_R15.1_A10_QRS_DTB5-StabilityV2_Enforcing.zip`,
   patches `0001`/`0002` in `patches/`.
