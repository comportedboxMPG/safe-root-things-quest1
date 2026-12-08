# shellcheck shell=sh
# Engine for features that toggle one Oculus shell preference through the
# on-device `oculuspreferences` tool (the same mechanism upstream FreeXR uses
# on Quest 2/3).
#
# A feature script sets these variables, sources common.sh and this file, and
# calls `srt_pref_main "$@"`:
#   SRT_FEATURE           short name, e.g. panel-scaling
#   SRT_FEATURE_DESC      one-line description
#   SRT_PREF_KEY          preference key
#   SRT_PREF_ON           value written by --enable
#   SRT_PREF_OFF          value written by --disable
#   SRT_PREF_RESTART_SHELL 1 to restart com.oculus.vrshell after a change
#
# Safety rule: if the current value cannot be read, nothing is changed,
# because --restore could not put the real original value back.

SRT_SHELL_PKG="com.oculus.vrshell"

srt_pref_usage() {
    cat <<EOF
$SRT_FEATURE — $SRT_FEATURE_DESC
Preference: $SRT_PREF_KEY  (--enable writes '$SRT_PREF_ON', --disable writes '$SRT_PREF_OFF')

Usage: sh $(basename "$0") [--check | --enable | --disable | --restore | --help] [--dry-run]

  --check     Read-only. Verify the device, the tool and the current value.
  --enable    Save the original value (first time only), then write '$SRT_PREF_ON'.
  --disable   Save the original value (first time only), then write '$SRT_PREF_OFF'.
  --restore   Write back the exact value saved before the first change.
  --dry-run   Print what would be done without changing anything.
              On its own it previews --enable.
  --help      Show this help.

--enable/--disable/--restore need root: a QuestStack root shell works directly;
with Magisk/KernelSU/APatch the script calls su for you (SRT_NO_SU=1 to stop that).
Saved originals live in $SRT_STATE_DIR/pref/.
EOF
    [ "$SRT_PREF_RESTART_SHELL" = 1 ] && echo "Changes restart the Oculus shell ($SRT_SHELL_PKG); the headset is never rebooted."
    return 0
}

# Normalises `oculuspreferences --getc KEY` output into a bare value.
# Accepts "value", "KEY: value", "KEY = value", "KEY=value". Prints nothing
# and returns 1 if no boolean/integer value can be found.
srt_pref_parse() { # key output
    _line=$(printf '%s\n' "$2" | tr -d '\r' | sed '/^[[:space:]]*$/d' | tail -n 1)
    _line=$(srt_trim "$_line")
    case "$_line" in
        "$1"*) _line=$(printf '%s' "$_line" | sed "s/^$1[[:space:]]*[:=][[:space:]]*//") ;;
    esac
    _line=$(printf '%s' "$_line" | tr 'A-Z' 'a-z')
    case "$_line" in
        true|false) printf '%s' "$_line"; return 0 ;;
        -[0-9]*|[0-9]*)
            case "${_line#-}" in *[!0-9]*) return 1 ;; esac
            printf '%s' "$_line"; return 0 ;;
    esac
    return 1
}

srt_pref_get() { # key
    _out=$(oculuspreferences --getc "$1" 2>/dev/null) || return 1
    srt_pref_parse "$1" "$_out"
}

srt_pref_set() { # key value
    srt_run oculuspreferences --setc "$1" "$2"
}

srt_restart_shell() {
    [ "$SRT_PREF_RESTART_SHELL" = 1 ] || return 0
    if srt_have pm && [ -n "$(pm path "$SRT_SHELL_PKG" 2>/dev/null)" ]; then
        srt_info "Restarting the Oculus shell so the change takes effect (not a reboot)."
        srt_run am force-stop "$SRT_SHELL_PKG"
    else
        srt_warn "$SRT_SHELL_PKG not found; restart the headset UI yourself for the change to show."
    fi
}

srt_pref_state_label() {
    case "$1" in
        "$SRT_PREF_ON") echo "enabled" ;;
        "$SRT_PREF_OFF") echo "disabled" ;;
        *) echo "other value" ;;
    esac
}

srt_pref_read_or_die() {
    if ! SRT_PREF_CUR=$(srt_pref_get "$SRT_PREF_KEY"); then
        srt_die "$SRT_E_UNAVAILABLE" "Cannot read preference '$SRT_PREF_KEY'. Either this key does not exist on your Quest 1 firmware, or this oculuspreferences build cannot read values (--getc). Nothing was changed: without the original value, --restore would not be possible."
    fi
}

srt_pref_apply() { # value
    if ! srt_pref_set "$SRT_PREF_KEY" "$1"; then
        srt_write_failed "preference $SRT_PREF_KEY"
        srt_die "$SRT_E_GENERAL" "oculuspreferences --setc failed."
    fi
    if [ "$SRT_DRY_RUN" != 1 ]; then
        _now=$(srt_pref_get "$SRT_PREF_KEY") || _now="(unreadable)"
        if [ "$_now" != "$1" ]; then
            srt_warn "After writing '$1', $SRT_PREF_KEY reads back as '$_now'. The shell may be ignoring this key on Quest 1."
            return 1
        fi
        srt_info "$SRT_PREF_KEY is now '$1'."
    fi
    return 0
}

srt_pref_main() {
    srt_parse_action "--check --enable --disable --restore --help" "$@" || { srt_pref_usage; exit "$SRT_E_USAGE"; }
    [ "$SRT_ACTION" = --help ] && { srt_pref_usage; exit 0; }

    srt_require_quest1
    srt_require_tool oculuspreferences "the Oculus preference tool"
    [ "$SRT_ACTION" = --check ] || [ "$SRT_DRY_RUN" = 1 ] || srt_require_root

    _rc=0
    case "$SRT_ACTION" in
        --check)
            srt_info "Device: ${SRT_DEV_MODEL:-?} ($SRT_DEV_DEVICE), Android $SRT_DEV_RELEASE (API $SRT_DEV_SDK), build $SRT_DEV_BUILD"
            if SRT_PREF_CUR=$(srt_pref_get "$SRT_PREF_KEY"); then
                srt_info "$SRT_PREF_KEY = $SRT_PREF_CUR ($(srt_pref_state_label "$SRT_PREF_CUR"))"
            else
                srt_info "$SRT_PREF_KEY: cannot be read on this headset (key missing, unsupported --getc, or not root)."
                _rc=$SRT_E_UNAVAILABLE
            fi
            if srt_backup_exists pref "$SRT_PREF_KEY"; then
                srt_info "Saved original: $(srt_backup_read pref "$SRT_PREF_KEY")"
            else
                srt_info "Saved original: none"
            fi
            srt_is_root || srt_info "Not root: changes will need a root shell."
            ;;
        --enable|--disable)
            if [ "$SRT_ACTION" = --enable ]; then _target=$SRT_PREF_ON; else _target=$SRT_PREF_OFF; fi
            srt_pref_read_or_die
            if [ "$SRT_PREF_CUR" = "$_target" ]; then
                srt_info "$SRT_PREF_KEY is already '$_target'. Nothing to do."
                exit 0
            fi
            srt_backup_save pref "$SRT_PREF_KEY" "$SRT_PREF_CUR"
            srt_pref_apply "$_target" || _rc=$SRT_E_GENERAL
            srt_restart_shell
            ;;
        --restore)
            srt_backup_exists pref "$SRT_PREF_KEY" || srt_die "$SRT_E_NOBACKUP" "No saved original for $SRT_PREF_KEY in $SRT_STATE_DIR. Nothing was changed by these scripts, or it was already restored."
            _orig=$(srt_backup_read pref "$SRT_PREF_KEY")
            srt_info "Restoring $SRT_PREF_KEY to its saved original '$_orig'."
            if srt_pref_apply "$_orig"; then
                srt_backup_clear pref "$SRT_PREF_KEY"
            else
                _rc=$SRT_E_GENERAL
                srt_warn "Backup kept so you can retry --restore."
            fi
            srt_restart_shell
            ;;
    esac
    exit "$_rc"
}
