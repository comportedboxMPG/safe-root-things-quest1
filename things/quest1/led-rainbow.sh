#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Rainbow LED: cycles the status LED red -> green -> blue -> red.
# Port of upstream FreeXR things/colours.sh. Status on Quest 1: UNTESTED.
# The LED paths are detected at run time; nothing is written if no RGB LED
# class devices are found. Runs in the foreground; Ctrl+C (or --disable from
# another shell) stops it and restores the original LED state.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/led.sh
. "$SRT_DIR/lib/led.sh"

usage() {
    cat <<USAGE
led-rainbow — cycle the Quest 1 status LED through the rainbow.

Usage: sh $(basename "$0") [--check | --enable | --disable | --restore | --help] [--dry-run]

  --check     Read-only. List LED class devices and show what would be used.
  --enable    Save the LED state, then run the rainbow loop in the foreground.
              Ctrl+C stops it and restores the LED. To keep it running after
              you close adb: nohup sh $(basename "$0") --enable >/dev/null 2>&1 &
  --disable   Stop a running LED loop (it restores the LED as it exits).
  --restore   Put back the saved brightness/trigger values.
  --dry-run   Print the writes of one colour step instead of looping.
  --help      Show this help.

Needs root for everything except --check and --help.
USAGE
}

srt_parse_action "--check --enable --disable --restore --help" "$@" || { usage; exit "$SRT_E_USAGE"; }
[ "$SRT_ACTION" = --help ] && { usage; exit 0; }
srt_require_quest1
[ "$SRT_ACTION" = --check ] || [ "$SRT_DRY_RUN" = 1 ] || srt_require_root

DELAY=${SRT_LED_STEP_DELAY:-0.01}
MAX_CYCLES=${SRT_LED_MAX_CYCLES:-0}   # 0 = forever (tests set a limit)

case "$SRT_ACTION" in
    --check) srt_led_check; exit $? ;;
    --disable) srt_led_loop_stop; exit 0 ;;
    --restore)
        srt_led_require
        srt_led_loop_running && srt_die "$SRT_E_GENERAL" "An LED loop is running; use --disable to stop it."
        srt_led_restore || srt_die "$SRT_E_NOBACKUP" "No saved LED state to restore."
        exit 0 ;;
esac

# --enable
srt_led_require
srt_led_backup
srt_led_take
if [ "$SRT_DRY_RUN" = 1 ]; then
    srt_led_first_set 255 0 0
    srt_info "[dry-run] would loop red -> green -> blue every ${DELAY}s per step until stopped."
    exit 0
fi
srt_led_first_set 255 0 0
srt_led_loop_start
srt_info "Rainbow LED running (pid $$). Ctrl+C to stop."
cycles=0
while :; do
    i=0; while [ $i -le 255 ]; do srt_led_set $((255 - i)) $i 0; sleep "$DELAY"; i=$((i + 5)); done
    i=0; while [ $i -le 255 ]; do srt_led_set 0 $((255 - i)) $i; sleep "$DELAY"; i=$((i + 5)); done
    i=0; while [ $i -le 255 ]; do srt_led_set $i 0 $((255 - i)); sleep "$DELAY"; i=$((i + 5)); done
    cycles=$((cycles + 1))
    if [ "$MAX_CYCLES" -gt 0 ] && [ "$cycles" -ge "$MAX_CYCLES" ]; then break; fi
done
srt_led_loop_end
