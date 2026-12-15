# Eureka Kernel Build Script

## Host compatibility

Eureka Kernel build script uses Vortex Clang 14 toolchain which has been built on Ubuntu 21.10 and compatibility of that toolchain on other linux distros cannont be guaranteed. 
If you wish to use our build script and you are on another distro, then you can use Proton Clang 13 toolchain. Before executing the script, execute the following in the kernel source folder u cloned:

rm -rf toolchain

git clone --depth=1 https://github.com/kdrag0n/proton-clang.git toolchain/

## Build script executing methods:
Please add your telegram variables at line 32 in the script before executing it. In case you do not want to use it. Change "export BOT_TOKEN=0" to "export BOT_TOKEN=1".

### Option 1:
Run "./build.sh" to run the script in manual mode. This means you can choose what to build. You will get only anykernel flashlable zip with default DTB in this option.

### Option 2:
Run the script in automatic mode. This will build all kernels and you will get each device's AROMA flashable zip with all custom DTBs included.
If you are on HMP branch, then:
run "./build.sh auto hmp"
else if on EMS branch, then:
run "./build.sh auto ems"

### Build AROMA flashable zip only for 1 device.
Well, we did not add support for that because we did not deem it necessary :)
However, you can edit the build script before executing it. In the build_all() function at line 722. Comment out the devices which you do not want to build.
For example, assume I want only A30 AROMA zip. I will edit the script as follows:

SM_A105X         -> # SM_A105X

COMMON_STEPS     -> # COMMON_STEPS

SM_A205X         -> # SM_A205X

COMMON_STEPS     -> # COMMON_STEPS

SM_A202X         -> # SM_A202X

COMMON_STEPS     -> # COMMON_STEPS

SM_A305X         -> SM_A305X

COMMON_STEPS     -> COMMON_STEPS

SM_A307X         -> # SM_A307X

COMMON_STEPS     -> # COMMON_STEPS

SM_A405X         -> # SM_A405X

COMMON_STEPS     -> # COMMON_STEPS

### Option 3:
Run the script in DTB generator mode. This useful if you made some changes to Exynos7885 dts files. Note, when using option 1 or 2, default DTB is always regenerated from source. Only custom DTBs are prebuilt so as not to waste time rebuilding them each time.

To generate only default DTB (Please note that sound driver compatibility and selinux type depends on DTB. Please ensure that you edited what you need before):
run "./build.sh dtb"

To regenerate all prebuilt custom DTBs in the source (Sound driver compatibility and selinux type are already taken care by the script!):
run "./build.sh dtb auto"

## Rooting (APatch) - replaces KernelSU/SUSFS

This kernel no longer carries any KernelSU or SUSFS integration. It is
rooted with APatch instead:

1. Build the kernel as usual and flash the boot image.
2. Install the APatch app (https://github.com/bmax121/APatch) and patch
   the boot image with KernelPatch (KP) from the app; APatch patches the
   kernel binary directly and needs no source-side hooks.
3. CONFIG_KALLSYMS=y and CONFIG_KALLSYMS_ALL=y are enabled in all
   defconfigs so KernelPatch can resolve symbols in the built image.

Do not strip symbols from the built Image (objcopy -S) if you want the
most reliable KP experience.

## Backported features in this tree (from upstream Linux)

- TCP BBR congestion control + delivery-rate sampling (from 4.9);
  select with: sysctl -w net.ipv4.tcp_congestion_control=bbr and
  net.core.default_qdisc=fq (both BBR and cubic are built, cubic stays
  the default). BBR is incompatible with MPTCP (both use the same
  skb cb storage).
- WireGuard is compiled in (CONFIG_WIREGUARD=y).
- zstd 1.5.2 (from 6.1) - zram's default compressor is much faster now.
- lz4 updated to the 4.19 implementation.
- PSI (/proc/pressure/{cpu,memory,io}, from 4.20/5.4, global accounting);
  Android 11 lmkd can use it via ro.lmk.use_psi=true.
- arm64 queued spinlocks + queued rwlocks (from 4.19) instead of ticket
  locks - less cacheline bouncing on the 8-core big.LITTLE.
- rwsem wakeup logic updated to the 4.14 wake_q batched-wakeup
  implementation (less wait_lock hold time; helps mmap_sem users).
- SCHEDSTATS is disabled in release defconfigs (context-switch overhead).
