#!/system/bin/sh
# Eureka R16 QOL enabler — runtime knobs that ship as defaults in R16 or are
# one-shot tweaks (the sysfs equivalents of the Eureka QOL reference).
# Needs root. Run parts: sh R16_qol.sh [boost|cpusets|bypass|status]

do_boost() {
	# sched-tune: boost top-app group, prefer idle (energy-aware placement
	# pairs with schedutil, which is the compiled-in default governor)
	echo 5 > /dev/stune/top-app/schedtune.boost 2>/dev/null
	echo 1 > /dev/stune/top-app/schedtune.prefer_idle 2>/dev/null
	echo 0 > /dev/stune/schedtune.boost 2>/dev/null
}

do_cpusets() {
	# keep background work off the big cores
	echo 0-3 > /dev/cpuset/background/cpus 2>/dev/null
	echo 0-2 > /dev/cpuset/system-background/cpus 2>/dev/null
}

do_bypass() {
	# charging current bypass helpers (battery_v2 samsung driver)
	echo "$1" > /sys/class/power_supply/battery/batt_slate_mode 2>/dev/null
	echo "$1" > /sys/class/power_supply/battery/store_mode 2>/dev/null
}

do_status() {
	echo "kernel: $(uname -r)"
	echo "PSI: $(cat /proc/pressure/memory 2>/dev/null || echo 'psi=0?')"
	echo "tcp cc: $(cat /proc/sys/net/ipv4/tcp_congestion_control)  qdisc: $(sysctl -n net.core.default_qdisc 2>/dev/null)"
	echo "zram: $(cat /sys/block/zram0/comp_algorithm 2>/dev/null)"
	echo "governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)/$(cat /sys/devices/system/cpu/cpu6/cpufreq/scaling_governor)"
	echo "schedtune top-app: boost=$(cat /dev/stune/top-app/schedtune.boost 2>/dev/null) prefer_idle=$(cat /dev/stune/top-app/schedtune.prefer_idle 2>/dev/null)"
	echo "bypass: slate=$(cat /sys/class/power_supply/battery/batt_slate_mode 2>/dev/null) store=$(cat /sys/class/power_supply/battery/store_mode 2>/dev/null)"
	echo "esound headphone_gain: $(cat /sys/kernel/esound/headphone_gain 2>/dev/null)"
	echo "ekcal: $(cat /sys/devices/platform/dpu_7885/mdnie_control 2>/dev/null | head -c 40)"
	echo "bl floor: $(cat /sys/devices/platform/backlight/bl_tuning 2>/dev/null)"
}

case "${1:-status}" in
	boost)  do_boost ;;
	cpusets) do_cpusets ;;
	bypass) do_bypass "${2:-1}" ;;
	*)      do_status ;;
esac
