#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Rainbow draw_frame: flash the display red/green/blue with the on-device
# draw_frame tool. Port of upstream FreeXR things/drawframe.md.
# Status on Quest 1: UNTESTED — only runs if draw_frame exists. Nothing
# persists; stopping the script kills the draw_frame it started.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

usage() {
    cat <<USAGE
drawframe-rainbow — cycle the headset display through red, green and blue.

Usage: sh $(basename "$0") [--check | --enable | --help] [--dry-run]

  --check     Read-only. Report whether draw_frame exists.
  --enable    Run the loop in the foreground; Ctrl+C stops it and kills
              the last draw_frame so the screen returns to normal.
  --dry-run   Print the commands without running them.
  --help      Show this help.

Warning: full-screen colour flashes. Do not use if you are sensitive to
flashing lights.
USAGE
}

srt_parse_action "--check --enable --help" "$@" || { usage; exit "$SRT_E_USAGE"; }
[ "$SRT_ACTION" = --help ] && { usage; exit 0; }
srt_require_quest1

if [ "$SRT_ACTION" = --check ]; then
    if srt_have draw_frame; then srt_info "draw_frame: $(command -v draw_frame)"; exit 0; fi
    srt_info "draw_frame: not found on this headset (feature unavailable)."
    exit "$SRT_E_UNAVAILABLE"
fi
srt_require_tool draw_frame

if [ "$SRT_DRY_RUN" = 1 ]; then
    for c in -r -g -b; do printf '[dry-run] draw_frame %s 255 (for %ss, then kill)\n' "$c" "${SRT_DRAWFRAME_HOLD:-1}"; done
    exit 0
fi

p=""
cleanup() { [ -n "$p" ] && kill "$p" 2>/dev/null; p=""; }
trap 'cleanup; exit 0' INT TERM HUP
MAX_CYCLES=${SRT_DRAWFRAME_MAX_CYCLES:-0}
cycles=0
while :; do
    for c in -r -g -b; do
        draw_frame "$c" 255 & p=$!
        sleep "${SRT_DRAWFRAME_HOLD:-1}"
        cleanup
    done
    cycles=$((cycles + 1))
    if [ "$MAX_CYCLES" -gt 0 ] && [ "$cycles" -ge "$MAX_CYCLES" ]; then break; fi
done
cleanup
