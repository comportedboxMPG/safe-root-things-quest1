# shellcheck shell=sh
# shellcheck disable=SC2034  # variables are read by the scripts that source this file
# Safe Root Things — Quest 1 Edition: shared helpers.
#
# Sourced by every script in things/quest1/. Written for POSIX sh so it runs
# under the headset's /system/bin/sh (mksh) as well as dash/bash on a computer
# (the test suite mocks the Android commands).
#
# Environment overrides (used by the tests; normally leave unset):
#   SRT_SYSFS_ROOT   prefix for /sys and /proc paths (default: empty)
#   SRT_STATE_DIR    where original values are saved
#                    (default: /data/local/tmp/srt-quest1/state)

# ---------------------------------------------------------------- exit codes
SRT_E_OK=0
SRT_E_GENERAL=1
SRT_E_USAGE=2
SRT_E_DEVICE=3      # not an original Oculus Quest (monterey)
SRT_E_FIRMWARE=4    # firmware/Android version outside what we support
SRT_E_ROOT=5        # needs a root shell
SRT_E_UNAVAILABLE=6 # interface/command/key missing on this headset
SRT_E_NOBACKUP=7    # --restore with no saved original value

# ------------------------------------------------------------ known values
# Device identity, as reported by a Quest 1 on final firmware:
#   ro.product.device=monterey  ro.product.vendor.model=Quest
#   ro.build.version.sdk=29 (Android 10)
SRT_CODENAME="monterey"
SRT_REQUIRED_SDK=29
# The last firmware build Meta shipped for Quest 1, as documented by the
# community. Other builds only produce a warning.
SRT_REFERENCE_BUILD="49845030443200410"

SRT_SYSFS_ROOT="${SRT_SYSFS_ROOT:-}"
SRT_STATE_DIR="${SRT_STATE_DIR:-/data/local/tmp/srt-quest1/state}"
SRT_DRY_RUN=0

# ------------------------------------------------------------------ output
srt_info()  { printf '%s\n' "$*"; }
srt_warn()  { printf 'WARNING: %s\n' "$*" >&2; }
srt_err()   { printf 'ERROR: %s\n' "$*" >&2; }
srt_die()   { _c=$1; shift; srt_err "$*"; exit "$_c"; }

# Run a state-changing command, or only print it under --dry-run.
srt_run() {
    if [ "$SRT_DRY_RUN" = 1 ]; then
        printf '[dry-run] %s\n' "$*"
        return 0
    fi
    "$@"
}

# Write a value to a file, or only print it under --dry-run.
srt_write() { # value file
    if [ "$SRT_DRY_RUN" = 1 ]; then
        printf '[dry-run] echo %s > %s\n' "$1" "$2"
        return 0
    fi
    printf '%s\n' "$1" > "$2"
}

srt_have() { command -v "$1" >/dev/null 2>&1; }

srt_sys() { printf '%s%s' "$SRT_SYSFS_ROOT" "$1"; }

srt_trim() { printf '%s' "$1" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }

# ------------------------------------------------------------- properties
srt_prop() {
    if ! srt_have getprop; then
        printf ''
        return 1
    fi
    srt_trim "$(getprop "$1" 2>/dev/null)"
}

# ------------------------------------------------------------ device check
# Fills SRT_DEV_* variables. Never exits.
srt_detect_device() {
    SRT_DEV_DEVICE=$(srt_prop ro.product.device)
    SRT_DEV_VENDOR_DEVICE=$(srt_prop ro.product.vendor.device)
    SRT_DEV_HARDWARE=$(srt_prop ro.hardware)
    SRT_DEV_MODEL=$(srt_prop ro.product.model)
    [ -n "$SRT_DEV_MODEL" ] || SRT_DEV_MODEL=$(srt_prop ro.product.vendor.model)
    SRT_DEV_MANUFACTURER=$(srt_prop ro.product.manufacturer)
    SRT_DEV_RELEASE=$(srt_prop ro.build.version.release)
    SRT_DEV_SDK=$(srt_prop ro.build.version.sdk)
    SRT_DEV_BUILD=$(srt_prop ro.build.version.incremental)
    SRT_DEV_FINGERPRINT=$(srt_prop ro.build.fingerprint)
    SRT_DEV_PATCH=$(srt_prop ro.build.version.security_patch)
    SRT_DEV_ABI=$(srt_prop ro.product.cpu.abi)
}

# Returns 0 when the props identify an original Quest (monterey).
srt_is_quest1() {
    [ "$SRT_DEV_DEVICE" = "$SRT_CODENAME" ] && return 0
    [ "$SRT_DEV_VENDOR_DEVICE" = "$SRT_CODENAME" ] && return 0
    [ "$SRT_DEV_HARDWARE" = "$SRT_CODENAME" ] && return 0
    return 1
}

# Exits unless running on a Quest 1 with Android 10 (API 29).
srt_require_quest1() {
    srt_have getprop || srt_die "$SRT_E_DEVICE" \
        "getprop not found. These scripts must run on the headset (adb shell), not on your computer."
    srt_detect_device
    if ! srt_is_quest1; then
        srt_die "$SRT_E_DEVICE" "Unsupported device: ro.product.device='${SRT_DEV_DEVICE:-?}' model='${SRT_DEV_MODEL:-?}'. This edition only supports the original Oculus Quest (codename '$SRT_CODENAME'). For Quest 2/3/Pro use upstream FreeXR safe-root-things."
    fi
    case "$SRT_DEV_SDK" in
        ''|*[!0-9]*)
            srt_die "$SRT_E_FIRMWARE" "Could not read ro.build.version.sdk; refusing to continue." ;;
    esac
    if [ "$SRT_DEV_SDK" -ne "$SRT_REQUIRED_SDK" ]; then
        srt_die "$SRT_E_FIRMWARE" "Unsupported firmware: Android API $SRT_DEV_SDK (Android ${SRT_DEV_RELEASE:-?}). Quest 1 support here requires API $SRT_REQUIRED_SDK (Android 10, final Quest 1 firmware). Update the headset first."
    fi
    if [ "$SRT_DEV_BUILD" != "$SRT_REFERENCE_BUILD" ]; then
        srt_warn "Firmware build '${SRT_DEV_BUILD:-?}' is not the reference final build $SRT_REFERENCE_BUILD. Each script still checks that the interfaces it needs exist."
    fi
}

# ------------------------------------------------------------------- root
srt_uid() { id -u 2>/dev/null || echo unknown; }

srt_is_root() { [ "$(srt_uid)" = 0 ]; }

srt_require_root() {
    srt_is_root && return 0
    _hint="Run it from a root shell: adb shell, then su, then run the script."
    srt_have su || _hint="No 'su' binary found. This feature needs a headset that is already rooted; this project does not provide root."
    srt_die "$SRT_E_ROOT" "This action needs root (current uid: $(srt_uid)). $_hint"
}

# --------------------------------------------------------------- utilities
SRT_TOOLS="getprop setprop id am pm cmd dumpsys settings oculuspreferences rstest draw_frame su magisk toybox"

srt_list_tools() {
    for _t in $SRT_TOOLS; do
        if srt_have "$_t"; then
            printf '  %-18s %s\n' "$_t" "$(command -v "$_t")"
        else
            printf '  %-18s %s\n' "$_t" "(not found)"
        fi
    done
}

srt_require_tool() { # tool [reason]
    srt_have "$1" || srt_die "$SRT_E_UNAVAILABLE" "Required command '$1' is not available on this headset${2:+ ($2)}."
}

# ---------------------------------------------------------------- backups
# One file per saved value. A backup is written only if none exists, so
# running --enable twice never overwrites the true original.
srt_backup_path() { printf '%s/%s/%s' "$SRT_STATE_DIR" "$1" "$2"; }

srt_backup_exists() { [ -f "$(srt_backup_path "$1" "$2")" ]; }

srt_backup_read() { cat "$(srt_backup_path "$1" "$2")"; }

srt_backup_save() { # kind name value
    _bp=$(srt_backup_path "$1" "$2")
    if [ -f "$_bp" ]; then
        srt_info "Original value already saved in $_bp (keeping it)."
        return 0
    fi
    if [ "$SRT_DRY_RUN" = 1 ]; then
        printf '[dry-run] save original %s/%s = %s to %s\n' "$1" "$2" "$3" "$_bp"
        return 0
    fi
    mkdir -p "$(dirname "$_bp")" || srt_die "$SRT_E_GENERAL" "Cannot create $SRT_STATE_DIR"
    printf '%s\n' "$3" > "$_bp.tmp" && mv "$_bp.tmp" "$_bp" \
        || srt_die "$SRT_E_GENERAL" "Cannot write backup $_bp"
    srt_info "Saved original $2 = $3 ($_bp)"
}

srt_backup_clear() {
    srt_run rm -f "$(srt_backup_path "$1" "$2")"
}

# --------------------------------------------------------- argument parsing
# Sets SRT_ACTION from one of the allowed flags given in $1 (space separated).
# Remaining operands are left in SRT_ARGS (space separated, simple values only).
srt_parse_action() { # "allowed flags" "$@"
    _allowed=$1; shift
    SRT_ACTION=""
    SRT_ARGS=""
    for _a in "$@"; do
        case "$_a" in
            --dry-run) SRT_DRY_RUN=1 ;;
            --*)
                case " $_allowed " in
                    *" $_a "*) ;;
                    *) srt_err "Unknown or unsupported option for this feature: $_a"; SRT_ACTION=--help; return "$SRT_E_USAGE" ;;
                esac
                [ -n "$SRT_ACTION" ] && { srt_err "Only one action may be given."; SRT_ACTION=--help; return "$SRT_E_USAGE"; }
                SRT_ACTION=$_a ;;
            *) SRT_ARGS="${SRT_ARGS:+$SRT_ARGS }$_a" ;;
        esac
    done
    # --dry-run alone means: show what --enable would do.
    if [ -z "$SRT_ACTION" ]; then
        if [ "$SRT_DRY_RUN" = 1 ] && case " $_allowed " in *" --enable "*) true ;; *) false ;; esac; then
            SRT_ACTION=--enable
        else
            SRT_ACTION=--help
            return "$SRT_E_USAGE"
        fi
    fi
    return 0
}
