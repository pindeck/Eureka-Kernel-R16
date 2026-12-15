# Eureka Kernel R16 — Exynos 7885 (Galaxy A10 et al.)

Linux **4.4.302-p6** kernel for the Samsung Exynos 7885 family, taken from
[Eureka-Kernel](https://github.com/eurekadevelopment/Eureka-Kernel) `R15-Next @ 27f27909`,
with the **performance & battery backport series**, the **A10 bug fixes** and
**APatch** (replacing KernelSU/SUSFS).

Devices: Galaxy **A10** (SM-A105x, primary target), A20, A20e, A30, A30s, A40, M20.
Kernel release string: **`4.4.302-p6-Eureka_R16`** (from the branch name).

## Backports (the `perf-battery` series)

| Commit | What | From |
|---|---|---|
| 21b3b13 | KernelSU + SUSFS fully removed (root is APatch now) | — |
| 50bf521 | **TCP BBR** + delivery-rate sampling, cong_control dispatch | 4.9 |
| 7095a48 | **zstd 1.5.2** — ~2x faster compression for zram | 6.1 |
| 8453b2b | **lz4** 4.19 vintage (faster, hardened) | 4.19 |
| e082bde | **PSI** — /proc/pressure/{cpu,memory,io} for lmkd | 4.20/5.4 |
| 099aaed | **arm64 queued spinlocks + rwlocks** — less lock contention | 4.19 |
| 648f7db | **rwsem wake_q** batched wakeups (mmap_sem workloads) | 4.14 |
| 8302a51 | defconfig pack: WireGuard, cubic, BBR, fq, PSI, KALLSYMS_ALL | — |

Series archived at `patches/backports/` (apply with `git am` on a pristine
R15-Next checkout).

## A10 bug fixes on top

- **zswap/frontswap stack off** — R15-Next enabled zswap with
  `zswap_enabled = 1`; the zswap-in-front-of-zram churn loop is what made
  apps hang at "Installing…" forever (dex2oat). Whole stack disabled
  (`arch/arm64/configs/a10fix.config`).
- **Camera fixed on AOSP Q/R/S ROMs** — `ONEUI3_FIMC_IS2_CAMERA_HEADER`
  defaulted to `y`, shifting the kernel↔HAL `camera2_stream` metadata ABI.
  Now defaults to `n` (OneUI 3 / R-vendor builds must enable it).
- **wakelock.c** dangling `do_gc:` label (build break) restored.
- **ring_buffer.c** bogus `free_page(cpu_buffer->free_page)` (no such member) removed.
- **writeback interval** 15 s default (battery; was uninitialized).
- **Boeffla blocker**: `NETLINK` wakelock added to the default block list.
- KernelSU leftovers scrubbed (drivers/Makefile obj line, full-config stubs).

## Build (Galaxy A10)

```bash
# toolchain: Proton clang 13 (llvm b4fd512c — the proven compiler for this tree)
export TC=/path/to/proton-clang        # directory containing bin/clang

bash scripts/build_a10.sh all          # config -> dtb.img -> Image
```

The flow: `exynos7885-a10_defconfig` → merge `oneui.config` → `oneui2.config`
→ `a10fix.config` → `r16.config` → `olddefconfig` → `scripts/verify_config.sh`
(enforces every fix/backport symbol) → `dtb.img` (**DTB 5 "Stability V2"**
clocks, AOSP Q/R/S variant 2, SELinux enforcing) → `Image` (Proton clang 13,
ThinLTO). `scripts/bin/bc` is a self-contained bc shim for hosts without bc.

Other exynos7885 devices: use their defconfig + `r16.config` + the fix
fragments; all defconfigs already carry the backport enablement.

## Root: APatch (KernelPatch 0.13.9, no KernelSU)

- The kernel carries **no root hooks at all**; APatch binary-patches the
  final Image: `kptools` + the **EFAULT-fixed kpimg** in `apatch/bin/`.
- The fix: upstream 0.13.9's `compat_copy_to_user` chain lands on evdev's
  `bits_to_user` on this 4.4 Samsung tree and EFAULTs in the KP
  syscall-hook context (blank Superuser list, uneditable su path, endless
  "update KernelPatch" nag). The patched payload calls arm64's raw
  `__arch_copy_to_user` directly — see `patches/0010-*.patch`.
- The kpimg's compile-time string is pinned (`SOURCE_DATE_EPOCH`) to
  manager 11282's `13:19:33 Oct 10 2026`, so the version check passes.
- Rebuild the payload: `TARGET_COMPILE=aarch64-none-elf- bash apatch/build_kpimg.sh`
- Patch + verify: `bash apatch/patch_image.sh Image Image.kpt [SuperKey]`

### Flashables

```bash
bash scripts/package_zips.sh /path/to/out [SuperKey]
# Eureka_R16_A10_QRS_DTB5-StabilityV2_Enforcing_APatch.zip  <- pre-patched, flash this for root
# Eureka_R16_A10_QRS_DTB5-StabilityV2_Enforcing_NoRoot.zip  <- clean kernel, unroot/rollback
```

SuperKey default: `EurekaA10APatch` (printed on the recovery screen when
flashing the APatch zip). Install the APatch manager (11282 or newer), enter
the SuperKey, root is live. Do **not** re-patch boot from the manager — the
payload is already inside the Image. KPM does not work on 4.4 (GKI-only);
use APModules (install a metamodule first).

## Runtime tuning

`tools/R16_tuning.sh` — battery / balanced / performance profile switcher
(`su -c 'sh R16_tuning.sh performance'`). `tools/R16_qol.sh` — sched-tune
boost, cpuset pinning, charging bypass helpers, status view.

## Notes

- See `NOTES.md` (from upstream Eureka) and the full build/fix history in
  `docs/BUILD-NOTES.md` (this repo's build report).
- Branch **R16** is the build branch — the kernel release string comes from
  the branch name via setlocalversion.
