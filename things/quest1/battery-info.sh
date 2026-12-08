#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Battery diagnostics. Read-only: only reads power_supply files and dumpsys.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
case "${1:-}" in ''|--check) ;; --help) echo "Usage: sh $(basename "$0") [--check | --help]   (read-only)"; exit 0 ;; *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;; esac
srt_require_quest1

ps=$(srt_sys /sys/class/power_supply)
found=0
if [ -d "$ps" ]; then
    for d in "$ps"/*; do
        [ -d "$d" ] || continue
        found=1
        echo "== power_supply/$(basename "$d")"
        for f in type status health present capacity temp voltage_now current_now charge_full charge_full_design cycle_count; do
            [ -r "$d/$f" ] && printf '  %-20s %s\n' "$f" "$(srt_trim "$(cat "$d/$f" 2>/dev/null)")"
        done
    done
fi
[ "$found" = 1 ] || echo "power_supply sysfs: not available"
echo "== dumpsys battery"
if srt_have dumpsys; then dumpsys battery 2>/dev/null || echo "  (not readable)"; else echo "  dumpsys not available"; fi
echo "Note: temp is in tenths of a degree C, voltage_now/current_now in microvolts/microamps when present."
