# Volume/brightness keys (bound in mango/config.conf) -> change it, then flash a swaync toast with a progress bar.
# The synchronous hint makes each press replace the previous toast instead of stacking,
# and -e (transient) keeps them out of the control centre history.
#   osd vol up|down|mute
#   osd light up|down

show() { # tag icon summary value
	notify-send -e -a osd -t 1200 -u normal \
		-h string:x-canonical-private-synchronous:"$1" \
		-h string:synchronous:"$1" \
		-h int:value:"$4" \
		-i "$2" "$3" "$4%"
}

case "$1" in
vol)
	case "$2" in
	up) pamixer -i 5 ;;
	down) pamixer -d 5 ;;
	mute) pamixer --toggle-mute ;;
	esac
	v=$(pamixer --get-volume)
	if [ "$(pamixer --get-mute)" = true ]; then
		icon=audio-volume-muted; label="muted"
	elif [ "$v" -ge 66 ]; then
		icon=audio-volume-high; label="volume"
	elif [ "$v" -ge 33 ]; then
		icon=audio-volume-medium; label="volume"
	else
		icon=audio-volume-low; label="volume"
	fi
	show osd-vol "$icon" "$label" "$v"
	;;
light)
	case "$2" in
	up) brightnessctl -q -e1.5 -n1 set +5% ;;
	down) brightnessctl -q -e1.5 -n1 set 5%- ;;
	esac
	v=$(brightnessctl -e1.5 -m | cut -d, -f4 | tr -d %)
	show osd-light display-brightness-symbolic "brightness" "$v"
	;;
esac
