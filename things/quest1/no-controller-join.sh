#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Skip the 'controllers required' check when launching VR apps
# Port of upstream FreeXR things/nocontrollerjoin.md. Status on Quest 1: UNTESTED — the
# script refuses to change anything if the key cannot be read on your firmware.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
# shellcheck source=lib/pref.sh
. "$SRT_DIR/lib/pref.sh"

# shellcheck disable=SC2034  # read by lib/pref.sh
SRT_FEATURE="no-controller-join"
SRT_FEATURE_DESC="Skip the 'controllers required' check when launching VR apps"
SRT_PREF_KEY="vrshell_skip_launchcheck_requires_controllers_enabled"
SRT_PREF_ON="true"
SRT_PREF_OFF="false"
SRT_PREF_RESTART_SHELL=0

srt_pref_main "$@"
