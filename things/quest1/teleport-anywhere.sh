#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Remove the teleport limit in the home environment
# Port of upstream FreeXR things/disable_teleport_limit_in_home_environment.md. Status on Quest 1: UNTESTED — the
# script refuses to change anything if the key cannot be read on your firmware.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/pref.sh
. "$SRT_DIR/lib/pref.sh"

# shellcheck disable=SC2034  # read by lib/pref.sh
SRT_FEATURE="teleport-anywhere"
SRT_FEATURE_DESC="Remove the teleport limit in the home environment"
SRT_PREF_KEY="shell_teleport_anywhere"
SRT_PREF_ON="true"
SRT_PREF_OFF="false"
SRT_PREF_RESTART_SHELL=0

srt_pref_main "$@"
