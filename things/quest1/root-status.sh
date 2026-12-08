#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Root-status detection. Read-only. Does not obtain root.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

case "${1:-}" in
    ''|--check) PROBE=0 ;;
    --probe-su) PROBE=1 ;;
    --help) cat <<USAGE
Usage: sh $(basename "$0") [--check | --probe-su | --help]
  --check      Report uid, su/magisk presence and bootloader props (default).
  --probe-su   Also run 'su -c id -u' (Magisk may show a prompt in the headset).
USAGE
        exit 0 ;;
    *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;;
esac
srt_require_quest1

echo "uid: $(srt_uid)"
if srt_have su; then echo "su: $(command -v su)"; else echo "su: not found"; fi
if srt_have magisk; then echo "magisk: $(magisk -v 2>/dev/null || echo present)"; else echo "magisk: not found"; fi
echo "ro.boot.flash.locked: $(srt_prop ro.boot.flash.locked)"
echo "ro.boot.verifiedbootstate: $(srt_prop ro.boot.verifiedbootstate)"
echo "ro.build.type: $(srt_prop ro.build.type)"
echo "SELinux: $(getenforce 2>/dev/null || echo unknown)"

if srt_is_root; then
    echo "Result: ROOT (this shell is uid 0)"; exit 0
fi
if [ "$PROBE" = 1 ] && srt_have su; then
    if [ "$(su -c 'id -u' 2>/dev/null | tr -d '\r')" = 0 ]; then
        echo "Result: ROOT AVAILABLE via su (run 'su' before root-only scripts)"; exit 0
    fi
    echo "Result: su present but did not grant root"; exit "$SRT_E_ROOT"
fi
if srt_have su; then echo "Result: su present, not tested (use --probe-su)"; exit 0; fi
echo "Result: NOT ROOTED — only read-only features and --check/--dry-run work"
exit "$SRT_E_ROOT"
