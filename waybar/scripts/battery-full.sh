#
# Send a single "battery full" notification per charge cycle.
#
# Waybar re-fires on-charging-100 whenever the reported status flips
# (e.g. Charging <-> Full <-> Discharging while plugged in at 100%), so a
# flag file suppresses repeats until the battery drops back to 95%.
#
# Usage:
# 	battery-full.sh notify	(on-charging-100)
# 	battery-full.sh reset	(on-discharging-good, i.e. <= 95%)

FLAG="${XDG_RUNTIME_DIR:-/tmp}/waybar-battery-full"

case $1 in
	notify)
		# noclobber makes creation atomic, so simultaneous events can't
		# both get through
		(set -C; : > "$FLAG") 2> /dev/null || exit 0
		notify-send 'Battery Full (100%)' -i 'battery-100-charged'
		;;
	reset)
		rm -f "$FLAG"
		;;
	*)
		echo "Usage: ${0##*/} notify|reset" >&2
		exit 1
		;;
esac
