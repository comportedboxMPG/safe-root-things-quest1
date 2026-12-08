#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Custom LED colour: set the status LED to a fixed R G B colour.
# New for the Quest 1 edition (built on the same LED writes as colours.sh).
# Status on Quest 1: UNTESTED. The stock light HAL may overwrite the colour
# on the next charging or power event.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/led.sh
. "$SRT_DIR/lib/led.sh"

usage() {
    cat <<USAGE
led-color — set the Quest 1 status LED to a fixed colour.

Usage: sh $(basename "$0") --enable R G B [--dry-run]
       sh $(basename "$0") [--check | --restore | --help]

  --check          Read-only. List LED class devices.
  --enable R G B   Save the LED state, then set the colour (each 0-255).
                   Example: --enable 255 0 255   (magenta)
  --restore        Put back the saved brightness/trigger values.
  --dry-run        Print the writes without changing anything.
  --help           Show this help.
USAGE
}

srt_parse_action "--check --enable --restore --help" "$@" || { usage; exit "$SRT_E_USAGE"; }
[ "$SRT_ACTION" = --help ] && { usage; exit 0; }
srt_require_quest1
[ "$SRT_ACTION" = --check ] || [ "$SRT_DRY_RUN" = 1 ] || srt_require_root

case "$SRT_ACTION" in
    --check) srt_led_check; exit $? ;;
    --restore)
        srt_led_require
        srt_led_loop_running && srt_die "$SRT_E_GENERAL" "An LED loop is running; stop it with led-rainbow.sh --disable."
        srt_led_restore || srt_die "$SRT_E_NOBACKUP" "No saved LED state to restore."
        exit 0 ;;
esac

# shellcheck disable=SC2086
set -- $SRT_ARGS
if [ $# -ne 3 ]; then usage; exit "$SRT_E_USAGE"; fi
for v in "$@"; do
    case "$v" in ''|*[!0-9]*) srt_die "$SRT_E_USAGE" "Colour values must be whole numbers 0-255 (got '$v')." ;; esac
    [ "$v" -le 255 ] || srt_die "$SRT_E_USAGE" "Colour values must be 0-255 (got '$v')."
done
srt_led_require
srt_led_loop_running && srt_die "$SRT_E_GENERAL" "An LED loop is running; stop it with led-rainbow.sh --disable first."
srt_led_backup
srt_led_take
srt_led_first_set "$1" "$2" "$3"
[ "$SRT_DRY_RUN" = 1 ] || srt_info "LED set to $1 $2 $3. Undo with: sh $(basename "$0") --restore"
