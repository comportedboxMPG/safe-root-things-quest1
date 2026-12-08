#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Device detection: model/codename, Android version, root, available tools
# and system interfaces. Read-only. Exit 0 only on a supported Quest 1.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"

case "${1:-}" in
    ''|--check) ;;
    --help) echo "Usage: sh $(basename "$0") [--check | --help]   (read-only)"; exit 0 ;;
    *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;;
esac

if ! srt_have getprop; then
    srt_die "$SRT_E_DEVICE" "getprop not found. This script must run on the headset: adb push things/quest1 /data/local/tmp/srt-quest1 && adb shell sh /data/local/tmp/srt-quest1/detect-device.sh"
fi
srt_detect_device

echo "== Device"
echo "  model:          ${SRT_DEV_MODEL:-?} (${SRT_DEV_MANUFACTURER:-?})"
echo "  device:         ${SRT_DEV_DEVICE:-?}  vendor.device: ${SRT_DEV_VENDOR_DEVICE:-?}  hardware: ${SRT_DEV_HARDWARE:-?}"
echo "  abi:            ${SRT_DEV_ABI:-?}"
echo "== Firmware"
echo "  android:        ${SRT_DEV_RELEASE:-?} (API ${SRT_DEV_SDK:-?})"
echo "  build:          ${SRT_DEV_BUILD:-?}  (reference final Quest 1 build: $SRT_REFERENCE_BUILD)"
echo "  security patch: ${SRT_DEV_PATCH:-?}"
echo "  fingerprint:    ${SRT_DEV_FINGERPRINT:-?}"
echo "== Root"
srt_root_method
case "$SRT_ROOT_METHOD" in
    root-shell) echo "  root adb shell without su (QuestStack temporary root or adb root; ends at reboot)" ;;
    su-session) echo "  running as root via ${SRT_ROOT_PROVIDER:-su}" ;;
    none) echo "  not root (uid $(srt_uid)); no su provider found: root-only features unavailable" ;;
    *) echo "  not root yet (uid $(srt_uid)); $SRT_ROOT_PROVIDER found: root-only scripts call su for you" ;;
esac
echo "  bootloader: $(srt_bootloader_state)   SELinux: $(srt_selinux_mode) ($(srt_selinux_context))"
echo "== Command-line utilities"
srt_list_tools
echo "== System interfaces"
for p in /sys/class/leds /sys/class/power_supply/battery /sys/class/thermal; do
    if [ -e "$(srt_sys "$p")" ]; then echo "  $p: present"; else echo "  $p: missing"; fi
done
if srt_have pm; then
    for pkg in com.oculus.vrshell com.oculus.systemux; do
        if [ -n "$(pm path "$pkg" 2>/dev/null)" ]; then echo "  package $pkg: installed"; else echo "  package $pkg: not installed"; fi
    done
else
    echo "  pm: not available, packages not checked"
fi

echo "== Verdict"
if ! srt_is_quest1; then
    srt_err "Unsupported device '${SRT_DEV_DEVICE:-?}'. Only the original Oculus Quest ($SRT_CODENAME) is supported."
    exit "$SRT_E_DEVICE"
fi
if [ "$SRT_DEV_SDK" != "$SRT_REQUIRED_SDK" ]; then
    srt_err "Unsupported firmware: API ${SRT_DEV_SDK:-?}. Requires API $SRT_REQUIRED_SDK (Android 10, final Quest 1 firmware)."
    exit "$SRT_E_FIRMWARE"
fi
[ "$SRT_DEV_BUILD" = "$SRT_REFERENCE_BUILD" ] || srt_warn "Build $SRT_DEV_BUILD is not the reference build; features still check their own interfaces."
echo "  Supported: original Oculus Quest on Android 10."
