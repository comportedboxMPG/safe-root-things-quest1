#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Root-status detection. Read-only. Does not obtain root.
# Recognises: a root adb shell without su (QuestStack's temporary ionstack
# root, adb root), Magisk, KernelSU, APatch and other su providers, plus the
# bootloader lock state and SELinux mode/context.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

case "${1:-}" in
    ''|--check) PROBE=0 ;;
    --probe-su) PROBE=1 ;;
    --help) cat <<USAGE
Usage: sh $(basename "$0") [--check | --probe-su | --help]
  --check      Report root method, bootloader and SELinux state (default).
  --probe-su   Also run 'su -c id -u' (Magisk/KernelSU may show a prompt
               inside the headset).
Exit 0 if root is usable, 5 if not.
USAGE
        exit 0 ;;
    *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;;
esac
srt_require_quest1
srt_root_method

echo "uid:               $(srt_uid)"
echo "su:                $(command -v su 2>/dev/null || echo 'not found')"
echo "root provider:     ${SRT_ROOT_PROVIDER:-none found}"
echo "bootloader:        $(srt_bootloader_state) (ro.boot.flash.locked=$(srt_prop ro.boot.flash.locked), verifiedbootstate=$(srt_prop ro.boot.verifiedbootstate))"
echo "build type:        $(srt_prop ro.build.type)"
echo "SELinux:           $(srt_selinux_mode), context $(srt_selinux_context)"

case "$SRT_ROOT_METHOD" in
    root-shell)
        echo "Result: ROOT SHELL without su. This matches QuestStack's temporary ionstack root (or adb root). It ends when the headset reboots. Scripts run directly from this shell."
        [ "$(srt_selinux_mode)" = Enforcing ] && echo "        SELinux is Enforcing: some writes (such as LED sysfs) may still be refused in this context. The scripts detect and report that."
        exit 0 ;;
    su-session)
        echo "Result: ROOT (this shell is uid 0, via ${SRT_ROOT_PROVIDER:-su})."
        exit 0 ;;
    magisk|kernelsu|apatch|su)
        if [ "$PROBE" = 1 ]; then
            if srt_su_works; then
                echo "Result: ROOT AVAILABLE via $SRT_ROOT_PROVIDER. Root-only scripts call su for you."
                exit 0
            fi
            echo "Result: $SRT_ROOT_PROVIDER is installed but did not grant root to Shell. Allow com.android.shell in its app, then retry."
            exit "$SRT_E_ROOT"
        fi
        echo "Result: $SRT_ROOT_PROVIDER found, not tested (use --probe-su). Root-only scripts call su for you."
        exit 0 ;;
esac
if [ "$(srt_bootloader_state)" = unlocked ]; then
    echo "Result: NOT ROOTED, bootloader unlocked (for example after QuestStack, which factory-resets at the end). Only read-only features, --check and --dry-run work."
else
    echo "Result: NOT ROOTED. Only read-only features, --check and --dry-run work."
fi
exit "$SRT_E_ROOT"
