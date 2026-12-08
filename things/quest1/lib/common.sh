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
# Absolute path of the running script (callers set SRT_DIR before sourcing).
SRT_SCRIPT="${SRT_DIR:-.}/$(basename "$0")"
SRT_ORIG_ARGS=""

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
    if ! { printf '%s\n' "$1" > "$2"; } 2>/dev/null; then
        srt_write_failed "$2"
        return 1
    fi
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

# Bootloader state as reported by the bootloader (read-only props).
srt_bootloader_state() {
    _lk=$(srt_prop ro.boot.flash.locked)
    _vb=$(srt_prop ro.boot.verifiedbootstate)
    if [ "$_lk" = 0 ] || [ "$_vb" = orange ]; then echo unlocked
    elif [ "$_lk" = 1 ] || [ "$_vb" = green ]; then echo locked
    else echo unknown; fi
}

srt_selinux_mode() {
    if srt_have getenforce; then srt_trim "$(getenforce 2>/dev/null)"; else echo unknown; fi
}

srt_selinux_context() {
    _ctx=$(id -Z 2>/dev/null) || _ctx=""
    [ -n "$_ctx" ] || _ctx=$(cat /proc/self/attr/current 2>/dev/null | tr -d '\0') || _ctx=""
    printf '%s' "${_ctx:-unknown}"
}

# Works out how this headset is rooted. Sets SRT_ROOT_METHOD to one of
#   root-shell  this shell is uid 0 and there is no su (QuestStack/ionstack
#               temporary root, or adb root on a debug build)
#   su-session  this shell is uid 0 and su exists (you already ran su)
#   magisk | kernelsu | apatch | su   a su provider exists, shell not root yet
#   none        no root found
# and SRT_ROOT_PROVIDER to a human-readable description.
srt_root_method() {
    _adb=$(srt_sys /data/adb)
    SRT_ROOT_PROVIDER=""
    if srt_have magisk || [ -e "$_adb/magisk" ]; then
        _v=$(magisk -v 2>/dev/null | tr -d '\r')
        SRT_ROOT_PROVIDER="Magisk${_v:+ $_v}"
    elif srt_have ksud || [ -e "$_adb/ksud" ]; then
        SRT_ROOT_PROVIDER="KernelSU"
    elif srt_have apd || [ -e "$_adb/apd" ]; then
        SRT_ROOT_PROVIDER="APatch"
    elif srt_have su; then
        SRT_ROOT_PROVIDER="su ($(command -v su))"
    fi
    if srt_is_root; then
        if srt_have su; then SRT_ROOT_METHOD=su-session; else SRT_ROOT_METHOD=root-shell; fi
    else
        case "$SRT_ROOT_PROVIDER" in
            Magisk*) SRT_ROOT_METHOD=magisk ;;
            KernelSU) SRT_ROOT_METHOD=kernelsu ;;
            APatch) SRT_ROOT_METHOD=apatch ;;
            su*) SRT_ROOT_METHOD=su ;;
            *) SRT_ROOT_METHOD=none ;;
        esac
    fi
}

# Quote one argument for re-use inside sh -c / su -c.
srt_quote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# Variables carried across su, because some su builds reset the environment.
SRT_FORWARD_VARS="SRT_STATE_DIR SRT_SYSFS_ROOT SRT_LED_RED SRT_LED_GREEN SRT_LED_BLUE SRT_LED_INTERVAL SRT_LED_STEP_DELAY SRT_LED_MAX_CYCLES SRT_DRAWFRAME_HOLD SRT_DRAWFRAME_MAX_CYCLES"

srt_su_works() { [ "$(su -c 'id -u' 2>/dev/null | tr -d '\r')" = 0 ]; }

# Make sure the action runs as root:
#  - already uid 0 (QuestStack root shell, or after `su`): carry on;
#  - a su provider (Magisk, KernelSU, APatch, other): re-run this same
#    script through `su -c`, so you do not have to type su yourself;
#  - otherwise stop with an explanation. Set SRT_NO_SU=1 to never call su.
srt_require_root() {
    srt_is_root && return 0
    if [ "${SRT_ELEVATED:-0}" = 1 ]; then
        srt_die "$SRT_E_ROOT" "su ran this script but it is still uid $(srt_uid). Your su provider did not give a root shell."
    fi
    srt_root_method
    if [ "${SRT_NO_SU:-0}" != 1 ] && srt_have su; then
        srt_info "Not root (uid $(srt_uid)). Asking $SRT_ROOT_PROVIDER for root; accept the prompt inside the headset if one appears."
        if srt_su_works; then
            _cmd="SRT_ELEVATED=1"
            for _v in $SRT_FORWARD_VARS; do
                eval "_val=\${$_v:-}"
                # shellcheck disable=SC2154
                [ -n "$_val" ] && _cmd="$_cmd $_v=$(srt_quote "$_val")"
            done
            _cmd="$_cmd sh $(srt_quote "$SRT_SCRIPT") $SRT_ORIG_ARGS"
            su -c "$_cmd"
            exit $?
        fi
        srt_die "$SRT_E_ROOT" "$SRT_ROOT_PROVIDER did not grant root. In Magisk (or KernelSU/APatch), allow root for 'Shell' (com.android.shell), then try again, or run 'su' yourself first."
    fi
    if [ "${SRT_NO_SU:-0}" = 1 ] && srt_have su; then
        srt_die "$SRT_E_ROOT" "This action needs root and SRT_NO_SU=1 is set. Run 'su' first."
    fi
    if [ "$(srt_bootloader_state)" = unlocked ]; then
        srt_die "$SRT_E_ROOT" "This action needs root. The bootloader is unlocked (for example by QuestStack), but this shell is uid $(srt_uid) and there is no su. QuestStack's root shell is temporary and ends when the headset reboots, and its full unlock run factory-resets the headset. For persistent root you need a su provider such as Magisk. This project does not install one."
    fi
    srt_die "$SRT_E_ROOT" "This action needs root (current uid: $(srt_uid)), and no su binary was found. This feature needs a headset that is already rooted (a QuestStack root shell, or Magisk/KernelSU/APatch). This project does not provide root."
}

# Explain a failed write as root: usually SELinux, not file permissions.
srt_write_failed() { # file
    _m=$(srt_selinux_mode); _c=$(srt_selinux_context)
    srt_err "Could not write $1 (uid $(srt_uid), SELinux $_m, context $_c)."
    if srt_is_root && [ "$_m" = Enforcing ]; then
        case "$_c" in
            *magisk*|*su:s0*|*ksu*) srt_err "Even your root context was refused, so the kernel or SELinux policy blocks this file." ;;
            *) srt_err "You are uid 0, but in the restricted SELinux context '$_c', which is typical of a temporary exploit root shell such as QuestStack's. SELinux is probably blocking the write. Magisk/KernelSU root (context u:r:magisk:s0 or u:r:su:s0) is normally allowed. This project does not switch SELinux to permissive for you." ;;
        esac
    fi
}

# --------------------------------------------------------------- utilities
SRT_TOOLS="getprop setprop id am pm cmd dumpsys settings getenforce oculuspreferences rstest draw_frame su magisk ksud apd toybox"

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
    SRT_ORIG_ARGS=""
    for _a in "$@"; do SRT_ORIG_ARGS="$SRT_ORIG_ARGS $(srt_quote "$_a")"; done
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
