#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Void transition between apps (--enable) instead of the immersive transition (--disable)
# Port of upstream FreeXR things/voidtransition.md. Status on Quest 1: UNTESTED — the
# script refuses to change anything if the key cannot be read on your firmware.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/pref.sh
. "$SRT_DIR/lib/pref.sh"

# shellcheck disable=SC2034  # read by lib/pref.sh
SRT_FEATURE="void-transition"
SRT_FEATURE_DESC="Void transition between apps (--enable) instead of the immersive transition (--disable)"
SRT_PREF_KEY="shell_immersive_transitions_enabled"
SRT_PREF_ON="false"
SRT_PREF_OFF="true"
SRT_PREF_RESTART_SHELL=1

srt_pref_main "$@"
