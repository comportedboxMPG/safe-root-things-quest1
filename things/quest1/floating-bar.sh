#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Floating control bar under apps: disable/enable the shell component.
# Port of upstream FreeXR things/floatingbar.md. Status on Quest 1: UNTESTED.
# Upstream names two components: ControlBarActivity (shell v77+) and
# ControlBarPanelService (older shells). Quest 1 firmware is far older than
# v77, so the service is the likely one, but the script only acts on a
# component that the package manager actually reports for com.oculus.vrshell.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

PKG=com.oculus.vrshell
CANDIDATES="com.oculus.panelapp.controlbar.ControlBarPanelService com.oculus.panelapp.controlbar.ControlBarActivity"

usage() {
    cat <<USAGE
floating-bar — hide (--disable) or show (--enable) the floating bar under apps.

Usage: sh $(basename "$0") [--check | --enable | --disable | --restore | --help] [--dry-run]

  --check     Read-only. Find which control-bar component exists and its state.
  --disable   Save the component state, then pm disable-user it (bar hidden).
  --enable    Save the component state, then pm enable it (bar shown).
  --restore   Return the component to the exact saved state
              (default / enabled / disabled).
  --dry-run   Print the pm commands without running them.
  --help      Show this help.
USAGE
}

pkg_dump() { dumpsys package "$PKG" 2>/dev/null; }

find_component() {
    _dump=$(pkg_dump)
    for _c in $CANDIDATES; do
        if printf '%s\n' "$_dump" | grep -q -F "$_c"; then printf '%s' "$_c"; return 0; fi
    done
    return 1
}

# default | enabled | disabled, from the User 0 disabledComponents /
# enabledComponents lists of dumpsys package.
component_state() { # class
    _dump=$(pkg_dump)
    _sect=$(printf '%s\n' "$_dump" | awk '
        /^[[:space:]]*disabledComponents:/ {s="disabled"; next}
        /^[[:space:]]*enabledComponents:/  {s="enabled"; next}
        /^[[:space:]]*[A-Za-z][A-Za-z ]*:/ {s=""}
        s != "" {gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print s " " $0}')
    if printf '%s\n' "$_sect" | grep -q -x -F "disabled $1"; then echo disabled
    elif printf '%s\n' "$_sect" | grep -q -x -F "enabled $1"; then echo enabled
    else echo default; fi
}

apply_state() { # state class
    case "$1" in
        disabled) srt_run pm disable-user --user 0 "$PKG/$2" ;;
        enabled)  srt_run pm enable --user 0 "$PKG/$2" ;;
        default)  srt_run pm default-state --user 0 "$PKG/$2" ;;
        *) srt_die "$SRT_E_GENERAL" "Unknown saved state '$1'." ;;
    esac
}

srt_parse_action "--check --enable --disable --restore --help" "$@" || { usage; exit "$SRT_E_USAGE"; }
[ "$SRT_ACTION" = --help ] && { usage; exit 0; }
srt_require_quest1
srt_require_tool pm
srt_require_tool dumpsys
[ "$SRT_ACTION" = --check ] || [ "$SRT_DRY_RUN" = 1 ] || srt_require_root

[ -n "$(pm path "$PKG" 2>/dev/null)" ] || srt_die "$SRT_E_UNAVAILABLE" "$PKG is not installed."
COMP=$(find_component) || srt_die "$SRT_E_UNAVAILABLE" "Neither control-bar component ($CANDIDATES) is listed by dumpsys package $PKG. This shell version has no floating bar component this script knows; nothing was changed."
KEY="floating-bar.$COMP"
STATE=$(component_state "$COMP")

case "$SRT_ACTION" in
    --check)
        srt_info "Component: $PKG/$COMP"
        srt_info "State: $STATE (bar $( [ "$STATE" = disabled ] && echo hidden || echo shown ))"
        if srt_backup_exists component "$KEY"; then srt_info "Saved original: $(srt_backup_read component "$KEY")"; else srt_info "Saved original: none"; fi
        ;;
    --enable|--disable)
        if [ "$SRT_ACTION" = --enable ]; then want=enabled; else want=disabled; fi
        if [ "$STATE" = "$want" ]; then srt_info "$COMP is already $want."; exit 0; fi
        srt_backup_save component "$KEY" "$STATE"
        apply_state "$want" "$COMP" || srt_die "$SRT_E_GENERAL" "pm failed."
        ;;
    --restore)
        srt_backup_exists component "$KEY" || srt_die "$SRT_E_NOBACKUP" "No saved state for $COMP."
        orig=$(srt_backup_read component "$KEY")
        srt_info "Restoring $COMP to '$orig'."
        apply_state "$orig" "$COMP" || srt_die "$SRT_E_GENERAL" "pm failed; backup kept."
        srt_backup_clear component "$KEY"
        ;;
esac
exit 0
