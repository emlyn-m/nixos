# Low-battery toasts for swaync (runs as battery-notify.service, see default.nix).
#
#   15%   normal    "battery low"        - times out, stays in the panel
#    5%   critical  "battery critical"   - sticks, plays a warning
#  0.5%   critical  "run."               - sticks, plays an alarm
#
# Each level fires once per discharge; they replace each other in place, and
# plugging in swaps whatever's showing for a short "phew". Percent comes from
# energy_now/energy_full (sysfs 'capacity' is whole numbers, useless for 0.5%).
# Nothing else is watching the battery (upower isn't running), so this is the
# only warning before a hard power-off.
#
#   battery-notify           watch forever
#   battery-notify preview   show all three toasts once

BAT=${BAT:-/sys/class/power_supply/BAT1}
SOUNDS=${SOUNDS:-@sounds@}
ID_FILE="${XDG_RUNTIME_DIR:-/tmp}/battery-notify.id"

LOW=15
CRITICAL=5
RUN=0.5

FG='#2e2b33'

pct() {
	if [ -r "$BAT/energy_now" ]; then
		awk -v n="$(cat "$BAT/energy_now")" -v f="$(cat "$BAT/energy_full")" 'BEGIN { printf "%.2f", n * 100 / f }'
	elif [ -r "$BAT/charge_now" ]; then
		awk -v n="$(cat "$BAT/charge_now")" -v f="$(cat "$BAT/charge_full")" 'BEGIN { printf "%.2f", n * 100 / f }'
	else
		cat "$BAT/capacity"
	fi
}

# "~42 min left" / "~1h 05m left", or nothing if the draw isn't known yet
# (prefixed with " · " unless $1 is "bare")
left() {
	[ -r "$BAT/power_now" ] && [ -r "$BAT/energy_now" ] || return
	awk -v e="$(cat "$BAT/energy_now")" -v p="$(cat "$BAT/power_now")" -v bare="$1" 'BEGIN {
		if (p <= 0) exit
		m = int(e / p * 60 + 0.5)
		if (bare != "bare") printf " · "
		if (m < 1) printf "<1 min left"
		else if (m < 60) printf "~%d min left", m
		else printf "~%dh %02dm left", m / 60, m % 60
	}'
}

discharging() { [ "$(cat "$BAT/status")" = Discharging ]; }

le() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a <= b) }'; }

# notify urgency icon summary body [extra notify-send args...]
# replaces whatever battery toast is currently up
notify() {
	u=$1 icon=$2 summary=$3 body=$4
	shift 4
	old=$(cat "$ID_FILE" 2>/dev/null)
	notify-send -p ${old:+-r "$old"} -a battery -u "$u" -i "$icon" "$@" "$summary" "$body" >"$ID_FILE"
}

sound() { pw-play "$SOUNDS/$1.oga" >/dev/null 2>&1 & }

fire() { # level pct
	p=$(printf '%.1f' "$2" | sed 's/\.0$//')
	case "$1" in
	1) notify normal battery-low "battery low" "$p%$(left)" ;;
	2) notify critical battery-caution "battery critical" "$p%$(left)"
	   sound dialog-warning ;;
	3) notify critical battery-empty "battery $p%" \
	   "<span size='300%' weight='800' foreground='$FG'>run.</span>
$(left bare)"
	   sound alarm-clock-elapsed ;;
	esac
}

if [ "$1" = preview ]; then
	fire 1 14.6; sleep 3
	fire 2 4.8; sleep 3
	fire 3 0.5
	exit
fi

level=0
while :; do
	if discharging; then
		p=$(pct)
		if le "$p" "$RUN"; then new=3
		elif le "$p" "$CRITICAL"; then new=2
		elif le "$p" "$LOW"; then new=1
		else new=0
		fi
		if [ "$new" -gt "$level" ]; then
			fire "$new" "$p"
			level=$new
		fi
	elif [ "$level" -gt 0 ]; then
		notify low battery-good-charging "phew ✿" "charging" -e -t 3000
		rm -f "$ID_FILE"
		level=0
	fi

	# poll faster the closer we get: 0.5% can be well under a minute
	if [ "$level" -ge 2 ]; then sleep 3
	elif [ "$level" -ge 1 ]; then sleep 10
	else sleep 30
	fi
done
