#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Controller information via the on-device rstest tool (upstream:
# things/controllerinfo.md). Read-only. No root needed.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
case "${1:-}" in ''|--check) ;; --help) echo "Usage: sh $(basename "$0") [--check | --help]   (runs 'rstest info', read-only)"; exit 0 ;; *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;; esac
srt_require_quest1
if ! srt_have rstest; then
    srt_die "$SRT_E_UNAVAILABLE" "rstest is not present on this firmware, so controller info is unavailable. Nothing else is tried: no verified Quest 1 alternative is known."
fi
rstest info
