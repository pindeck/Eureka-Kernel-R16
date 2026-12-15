#!/system/bin/sh
# Eureka R16 runtime profile switcher (battery / balanced / performance).
# The kernel boots with the balanced profile compiled in; this script
# switches at runtime. Needs root:
#   su -c 'sh /data/local/tmp/R16_tuning.sh [battery|balanced|performance]'
#
#   battery:     schedutil + anxiety + swappiness 80  + GPU adaptive
#   balanced:    schedutil + anxiety + swappiness 100 + GPU always_on
#   performance: interactive + zen  + swappiness 100 + GPU always_on
#
# GPU suspend-time coarse_demand is automatic in the driver.
# EK Manager profiles override this script if installed.

PROFILE="${1:-balanced}"

# cluster paths (cpu0-5 = little, cpu6-7 = big on Exynos 7885)
GOV_L=/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
GOV_B=/sys/devices/system/cpu/cpu6/cpufreq/scaling_governor
IO=/sys/class/block/sda/queue/scheduler
RA=/sys/class/block/sda/queue/read_ahead_kb
GPU=/sys/devices/14b00000.mali/power_policy

set_gov() { for c in 0 1 2 3 4 5; do echo "$1" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_governor 2>/dev/null; done
            for c in 6 7;     do echo "$2" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_governor 2>/dev/null; done; }

case "$PROFILE" in
	battery)
		set_gov schedutil schedutil
		echo anxiety > $IO
		echo 80 > /proc/sys/vm/swappiness
		echo adaptive > $GPU
		;;
	balanced)
		set_gov schedutil schedutil
		echo anxiety > $IO
		echo 100 > /proc/sys/vm/swappiness
		echo always_on > $GPU
		;;
	performance)
		set_gov interactive interactive
		echo zen > $IO
		echo 100 > /proc/sys/vm/swappiness
		echo always_on > $GPU
		;;
	*)
		echo "usage: R16_tuning.sh [battery|balanced|performance]"
		exit 1
		;;
esac

echo 0 > /proc/sys/vm/page-cluster
echo 128 > $RA

echo "== R16 profile: $PROFILE =="
echo "governor: $(cat $GOV_L) / $(cat $GOV_B)   io: $(cat $IO)"
echo "swappiness: $(cat /proc/sys/vm/swappiness)   page-cluster: $(cat /proc/sys/vm/page-cluster)"
echo "gpu: $(cat $GPU)   read_ahead: $(cat $RA)KB"

# ZRAM size stays ROM-managed; to resize (e.g. 1 GB):
#  echo 1024 > /sys/block/zram0/disksize   (after swapoff /sys/block/zram0)
