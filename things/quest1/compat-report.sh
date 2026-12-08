#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Firmware compatibility report: runs every feature's read-only --check on
# this headset and prints one line per feature. Changes nothing.
# Paste the output into an issue to help move features from "Untested".
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

case "${1:-}" in ''|--check) ;; --help) echo "Usage: sh $(basename "$0") [--check | --help]   (read-only)"; exit 0 ;; *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;; esac

sh "$SRT_DIR/detect-device.sh" --check
rc=$?
if [ "$rc" != 0 ]; then
    echo "Compatibility report stopped: device/firmware not supported (exit $rc)."
    exit "$rc"
fi

echo
echo "== Feature checks (read-only)"
for f in panel-scaling infinite-panels hulk-ui teleport-anywhere no-controller-join void-transition \
         floating-bar led-rainbow led-battery led-color drawframe-rainbow controller-info; do
    out=$(sh "$SRT_DIR/$f.sh" --check 2>&1)
    frc=$?
    case $frc in
        0) verdict="interface present" ;;
        "$SRT_E_UNAVAILABLE") verdict="UNAVAILABLE on this headset" ;;
        "$SRT_E_ROOT") verdict="needs root to check" ;;
        *) verdict="check failed (exit $frc)" ;;
    esac
    [ "$f" = controller-info ] && [ "$frc" = 0 ] && out="rstest info succeeded"
    printf '%-20s %s\n' "$f" "$verdict"
    printf '%s\n' "$out" | sed 's/^/    /' | head -n 12
done
echo
echo "Unsupported on Quest 1 (not implemented): navigator-fog, dock-editor, rebootless-ui-switching, report-to-library, dogfood-hub. See things/quest1/docs/COMPATIBILITY.md."
