#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Battery-level LED: green when full, fading through yellow to red when low.
# Port of upstream FreeXR things/powerindicatorled.sh. Status on Quest 1: UNTESTED.
# Differences from upstream: POSIX sh instead of (( )), polls every 30 s
# instead of busy-looping, restores the LED when stopped, and reads the
# battery level read-only (sysfs capacity, else dumpsys battery).
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/led.sh
. "$SRT_DIR/lib/led.sh"

usage() {
    cat <<USAGE
led-battery — show the battery level on the Quest 1 status LED.

Usage: sh $(basename "$0") [--check | --enable | --disable | --restore | --help] [--dry-run]

  --check     Read-only. Show the battery level source and LED devices.
  --enable    Save the LED state, then update the LED every ${SRT_LED_INTERVAL:-30}s in
              the foreground. Ctrl+C stops it and restores the LED.
  --disable   Stop a running LED loop (it restores the LED as it exits).
  --restore   Put back the saved brightness/trigger values.
  --dry-run   Print the colour for the current level without writing.
  --help      Show this help.

Note: while this runs, the LED no longer shows the stock charging colours.
USAGE
}

battery_level() {
    _cap=$(srt_sys /sys/class/power_supply/battery/capacity)
    if [ -r "$_cap" ]; then
        _v=$(srt_trim "$(cat "$_cap")")
    elif srt_have dumpsys; then
        _v=$(dumpsys battery 2>/dev/null | sed -n 's/^[[:space:]]*level:[[:space:]]*\([0-9]*\).*/\1/p' | head -n 1)
    fi
    case "$_v" in ''|*[!0-9]*) return 1 ;; esac
    printf '%s' "$_v"
}

# Same colour table as upstream.
colour_for() {
    l=$1
    if   [ "$l" -ge 95 ]; then echo "0 255 0"
    elif [ "$l" -ge 90 ]; then echo "64 255 0"
    elif [ "$l" -ge 80 ]; then echo "128 255 0"
    elif [ "$l" -ge 70 ]; then echo "180 255 0"
    elif [ "$l" -ge 60 ]; then echo "220 255 0"
    elif [ "$l" -ge 50 ]; then echo "255 255 0"
    elif [ "$l" -ge 40 ]; then echo "255 180 0"
    elif [ "$l" -ge 30 ]; then echo "255 128 0"
    elif [ "$l" -ge 20 ]; then echo "255 64 0"
    elif [ "$l" -ge 10 ]; then echo "255 32 0"
    else echo "255 0 0"
    fi
}

srt_parse_action "--check --enable --disable --restore --help" "$@" || { usage; exit "$SRT_E_USAGE"; }
[ "$SRT_ACTION" = --help ] && { usage; exit 0; }
srt_require_quest1
[ "$SRT_ACTION" = --check ] || [ "$SRT_DRY_RUN" = 1 ] || srt_require_root

INTERVAL=${SRT_LED_INTERVAL:-30}
MAX_CYCLES=${SRT_LED_MAX_CYCLES:-0}

case "$SRT_ACTION" in
    --check)
        if lvl=$(battery_level); then srt_info "Battery level: $lvl% -> LED colour $(colour_for "$lvl")"
        else srt_info "Battery level: not readable"; fi
        srt_led_check; exit $? ;;
    --disable) srt_led_loop_stop; exit 0 ;;
    --restore)
        srt_led_require
        srt_led_loop_running && srt_die "$SRT_E_GENERAL" "An LED loop is running; use --disable to stop it."
        srt_led_restore || srt_die "$SRT_E_NOBACKUP" "No saved LED state to restore."
        exit 0 ;;
esac

srt_led_require
lvl=$(battery_level) || srt_die "$SRT_E_UNAVAILABLE" "Cannot read the battery level (no $(srt_sys /sys/class/power_supply/battery/capacity) and no level in dumpsys battery)."
srt_led_backup
srt_led_take
if [ "$SRT_DRY_RUN" = 1 ]; then
    # shellcheck disable=SC2046
    srt_led_first_set $(colour_for "$lvl")
    exit 0
fi
# shellcheck disable=SC2046
srt_led_first_set $(colour_for "$lvl")
srt_led_loop_start
srt_info "Battery LED running (pid $$). Ctrl+C to stop."
cycles=0
while :; do
    if lvl=$(battery_level); then
        # shellcheck disable=SC2046
        srt_led_set $(colour_for "$lvl")
    fi
    cycles=$((cycles + 1))
    if [ "$MAX_CYCLES" -gt 0 ] && [ "$cycles" -ge "$MAX_CYCLES" ]; then break; fi
    sleep "$INTERVAL"
done
srt_led_loop_end
