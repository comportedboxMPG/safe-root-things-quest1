#!/bin/sh
# Safe Root Things — Quest 1 Edition: host test suite.
#
# Runs every Quest 1 script against mocked Android commands (tests/mocks/bin)
# and a fake sysfs tree, on macOS or Linux. No headset is involved: passing
# here proves script logic only, not behaviour on a real Quest 1.
#
# Usage: tests/run-tests.sh [shell]     shell defaults to /bin/sh
#        e.g. tests/run-tests.sh mksh   (mksh is the headset's /system/bin/sh)

TEST_SHELL=${1:-${TEST_SHELL:-/bin/sh}}
TEST_SHELL=$(command -v "$TEST_SHELL") || { echo "shell not found: $1"; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd)
Q1="$ROOT/things/quest1"
MOCKS="$ROOT/tests/mocks/bin"
TMPBASE=$(mktemp -d "${TMPDIR:-/tmp}/srt-q1-tests.XXXXXX")
trap 'rm -rf "$TMPBASE"' EXIT

PASS=0; FAIL=0; FAILED=""
CUR=""

# Host utilities the scripts may use; the sandbox PATH contains only these
# plus the selected mocks, so a host 'su' or missing Android tool can never
# leak into a test.
HOST_TOOLS="cat sed tr grep awk mkdir mv rm dirname basename head tail sleep kill printf cut wc ls env nohup"

# ---------------------------------------------------------------- fixtures
setup() { # test name
    CUR=$1; unset SRT_LED_RED SRT_LED_MAX_CYCLES SRT_DRAWFRAME_HOLD SRT_NO_SU
    T="$TMPBASE/$(echo "$1" | tr -c 'A-Za-z0-9\n' '_')"
    mkdir -p "$T/bin" "$T/state/prefs" "$T/state/packages" "$T/sys" "$T/srt"
    # Link real binaries (not shell builtins): mksh, like the headset's
    # shell, has no builtin printf, and toybox supplies one on Android.
    for t in $HOST_TOOLS; do
        for d in /usr/bin /bin /usr/local/bin /opt/homebrew/bin; do
            if [ -x "$d/$t" ]; then ln -s "$d/$t" "$T/bin/$t"; break; fi
        done
    done
    ln -s "$TEST_SHELL" "$T/bin/sh"
    for m in getprop id oculuspreferences am pm dumpsys getenforce; do ln -s "$MOCKS/$m" "$T/bin/$m"; done
    MOCK_STATE="$T/state"
    export MOCK_STATE
    SRT_SYSFS_ROOT="$T/sys"; SRT_STATE_DIR="$T/srt"
    export SRT_SYSFS_ROOT SRT_STATE_DIR
    quest1_props
    echo 2000 > "$MOCK_STATE/uid"
    touch "$MOCK_STATE/packages/com.oculus.vrshell" "$MOCK_STATE/packages/com.oculus.systemux"
    : > "$MOCK_STATE/calls.log"
}

# Properties reported by a Quest 1 on its final firmware.
quest1_props() {
    cat > "$MOCK_STATE/props" <<EOF
ro.product.device=monterey
ro.product.vendor.device=monterey
ro.hardware=monterey
ro.product.model=Quest
ro.product.manufacturer=Oculus
ro.build.version.release=10
ro.build.version.sdk=29
ro.build.version.incremental=49845030443200410
ro.build.fingerprint=oculus/vr_monterey/monterey:10/QQ3A.200805.001/49845030443200410:user/release-keys
ro.build.version.security_patch=2024-07-05
ro.product.cpu.abi=arm64-v8a
ro.boot.flash.locked=0
ro.boot.verifiedbootstate=orange
ro.build.type=user
EOF
}
setprop_mock() { # key value
    grep -v "^$1=" "$MOCK_STATE/props" > "$MOCK_STATE/props.new"
    echo "$1=$2" >> "$MOCK_STATE/props.new"
    mv "$MOCK_STATE/props.new" "$MOCK_STATE/props"
}
as_root() { echo 0 > "$MOCK_STATE/uid"; }
add_mock() { for m in "$@"; do ln -sf "$MOCKS/$m" "$T/bin/$m"; done; }
del_mock() { for m in "$@"; do rm -f "$T/bin/$m"; done; }
pref() { echo "$2" > "$MOCK_STATE/prefs/$1"; }
pref_val() { cat "$MOCK_STATE/prefs/$1"; }

make_led() { # name brightness [trigger-file-content] [max]
    d="$T/sys/sys/class/leds/$1"; mkdir -p "$d"
    echo "$2" > "$d/brightness"
    echo "${4:-255}" > "$d/max_brightness"
    [ -n "${3:-}" ] && echo "$3" > "$d/trigger"
    return 0
}
rgb_leds() { make_led red 0 "[none] timer"; make_led green 0 "[none] timer"; make_led blue 0 "[none] timer"; }
led_val() { cat "$T/sys/sys/class/leds/$1/brightness"; }

# Run a script in the sandbox. Sets OUT and RC.
run() { # script args...
    s=$1; shift
    OUT=$(cd "$T" && env -i PATH="$T/bin" HOME="$T" MOCK_STATE="$MOCK_STATE" \
        SRT_SYSFS_ROOT="$SRT_SYSFS_ROOT" SRT_STATE_DIR="$SRT_STATE_DIR" \
        SRT_LED_STEP_DELAY="${SRT_LED_STEP_DELAY:-0}" SRT_LED_MAX_CYCLES="${SRT_LED_MAX_CYCLES:-1}" \
        SRT_LED_INTERVAL="${SRT_LED_INTERVAL:-0}" SRT_DRAWFRAME_HOLD="${SRT_DRAWFRAME_HOLD:-0}" \
        SRT_DRAWFRAME_MAX_CYCLES=1 SRT_LED_RED="${SRT_LED_RED:-}" SRT_NO_SU="${SRT_NO_SU:-}" \
        "$TEST_SHELL" "$Q1/$s" "$@" 2>&1)
    RC=$?
}

# --------------------------------------------------------------- asserts
ok()   { PASS=$((PASS + 1)); }
bad()  { FAIL=$((FAIL + 1)); FAILED="$FAILED
  - $CUR: $*"; printf '    output was:\n%s\n' "$OUT" | sed 's/^/      /' | head -n 25; }
assert_rc()        { if [ "$RC" = "$1" ]; then ok; else bad "expected exit $1, got $RC"; fi; }
assert_out()       { case "$OUT" in *"$1"*) ok ;; *) bad "output missing '$1'" ;; esac; }
assert_not_out()   { case "$OUT" in *"$1"*) bad "output unexpectedly contains '$1'" ;; *) ok ;; esac; }
assert_eq()        { if [ "$1" = "$2" ]; then ok; else bad "${3:-value}: expected '$2', got '$1'"; fi; }
assert_file()      { if [ -f "$1" ]; then ok; else bad "missing file $1"; fi; }
assert_no_file()   { if [ -f "$1" ]; then bad "unexpected file $1"; else ok; fi; }
assert_called()    { if grep -q -F -- "$1" "$MOCK_STATE/calls.log"; then ok; else bad "expected call '$1'"; fi; }
assert_not_called(){ if grep -q -F -- "$1" "$MOCK_STATE/calls.log"; then bad "unexpected call '$1'"; else ok; fi; }

t() { printf '  %s\n' "$1"; setup "$1"; }

ALL_SCRIPTS=$(cd "$Q1" && ls ./*.sh | sed 's|^\./||')
PREF_FEATURES="panel-scaling:panel_scaling:true:1 infinite-panels:debug_infinite_spatial_panels_enabled:true:1 hulk-ui:ocui_hulk_ui_enabled:true:1 teleport-anywhere:shell_teleport_anywhere:true:0 no-controller-join:vrshell_skip_launchcheck_requires_controllers_enabled:true:0 void-transition:shell_immersive_transitions_enabled:false:1"

echo "Shell under test: $TEST_SHELL"

# ================================================================ syntax
echo "[syntax]"
for f in "$Q1"/*.sh "$Q1"/lib/*.sh "$MOCKS"/* "$0"; do
    CUR="syntax $(basename "$f")"; OUT=""
    if "$TEST_SHELL" -n "$f" 2>/dev/null; then ok; else OUT=$("$TEST_SHELL" -n "$f" 2>&1); bad "syntax error"; fi
done

# =============================================================== help/usage
echo "[help and usage]"
for s in $ALL_SCRIPTS; do
    t "help $s"; run "$s" --help; assert_rc 0
    t "bad option $s"; run "$s" --bogus; assert_rc 2
done

# ======================================================== device detection
echo "[device detection]"
t "detect quest1"; run detect-device.sh
assert_rc 0; assert_out "Supported: original Oculus Quest"; assert_out "android:        10 (API 29)"; assert_not_out WARNING

t "detect quest2 rejected"; setprop_mock ro.product.device eureka; setprop_mock ro.product.vendor.device eureka; setprop_mock ro.hardware eureka
run detect-device.sh; assert_rc 3; assert_out "Only the original Oculus Quest"

t "detect via vendor.device only"; setprop_mock ro.product.device ""; run detect-device.sh; assert_rc 0

t "detect quest3 rejected by features"; setprop_mock ro.product.device panther; setprop_mock ro.product.vendor.device panther; setprop_mock ro.hardware panther; as_root
pref panel_scaling false; run panel-scaling.sh --enable; assert_rc 3; assert_eq "$(pref_val panel_scaling)" false "pref untouched"

t "no getprop (run on computer)"; del_mock getprop; run detect-device.sh; assert_rc 3; assert_out "must run on the headset"
t "no getprop features"; del_mock getprop; run panel-scaling.sh --check; assert_rc 3

t "detect lists tools and interfaces"; add_mock rstest; rgb_leds; run detect-device.sh
assert_out "rstest"; assert_out "/sys/class/leds: present"; assert_out "/sys/class/thermal: missing"; assert_out "su                 (not found)"
assert_out "package com.oculus.vrshell: installed"

t "detect root state non-root"; run detect-device.sh; assert_out "not root (uid 2000); no su provider found"
t "detect root state su present"; add_mock su; run detect-device.sh; assert_out "root-only scripts call su for you"
t "detect root state magisk"; add_mock su magisk; run detect-device.sh; assert_out "Magisk 27.0:MAGISK:R found"
t "detect root state root shell"; as_root; run detect-device.sh; assert_out "root adb shell without su"
t "detect root state su session"; as_root; add_mock su; run detect-device.sh; assert_out "running as root via su"
t "detect selinux and bootloader"; run detect-device.sh; assert_out "bootloader: unlocked"; assert_out "SELinux: Enforcing (u:r:shell:s0)"

# ============================================================== firmware
echo "[unsupported firmware]"
t "old android api 25"; setprop_mock ro.build.version.sdk 25; setprop_mock ro.build.version.release 7.1.1
run detect-device.sh; assert_rc 4; assert_out "API 25"
t "old firmware blocks features"; setprop_mock ro.build.version.sdk 25; as_root; pref hulk_ui x
run hulk-ui.sh --enable; assert_rc 4; assert_not_called "--setc"
t "unreadable sdk"; setprop_mock ro.build.version.sdk ""; run panel-scaling.sh --check; assert_rc 4
t "non-reference build warns only"; setprop_mock ro.build.version.incremental 49845030180500400
run detect-device.sh; assert_rc 0; assert_out "WARNING: Build 49845030180500400"

# ============================================================== non-root
echo "[non-root operation]"
for spec in $PREF_FEATURES; do
    IFS=:; set -- $spec; unset IFS
    t "non-root enable refused $1"; add_mock su; pref "$2" "$( [ "$3" = true ] && echo false || echo true)"
    before=$(pref_val "$2"); run "$1.sh" --enable
    assert_rc 5; assert_out "did not grant root"; assert_eq "$(pref_val "$2")" "$before" "pref unchanged"; assert_not_called "--setc"
    t "non-root check allowed $1"; pref "$2" false; run "$1.sh" --check; assert_rc 0; assert_out "$2 = false"; assert_out "Not root"
done
t "non-root without su explains"; pref panel_scaling false; run panel-scaling.sh --enable; assert_rc 5; assert_out "This project does not install one"
t "non-root led check"; rgb_leds; run led-rainbow.sh --check; assert_rc 0; assert_out "Using: red=red"
t "non-root led enable refused"; rgb_leds; run led-color.sh --enable 1 2 3; assert_rc 5; assert_eq "$(led_val red)" 0 "led"
t "non-root floating bar refused"; echo com.oculus.panelapp.controlbar.ControlBarPanelService > "$MOCK_STATE/known_components"
run floating-bar.sh --disable; assert_rc 5; assert_not_called "pm disable-user"
t "non-root utilities work"; add_mock rstest; run controller-info.sh; assert_rc 0; assert_out "Controller: left"
t "battery-info non-root"; mkdir -p "$T/sys/sys/class/power_supply/battery"; echo 64 > "$T/sys/sys/class/power_supply/battery/capacity"; echo 310 > "$T/sys/sys/class/power_supply/battery/temp"
run battery-info.sh; assert_rc 0; assert_out "capacity             64"; assert_out "level: 77"

# ============================================================ root writes
echo "[root-required operation]"
for spec in $PREF_FEATURES; do
    IFS=:; set -- $spec; unset IFS
    off=$( [ "$3" = true ] && echo false || echo true)
    t "root enable $1"; as_root; pref "$2" "$off"
    run "$1.sh" --enable; assert_rc 0
    assert_eq "$(pref_val "$2")" "$3" "pref after enable"
    assert_file "$SRT_STATE_DIR/pref/$2"; assert_eq "$(cat "$SRT_STATE_DIR/pref/$2")" "$off" "saved original"
    if [ "$4" = 1 ]; then assert_called "am force-stop com.oculus.vrshell"; else assert_not_called "am force-stop"; fi
    assert_not_called "reboot"
    t "root disable $1"; as_root; pref "$2" "$3"; run "$1.sh" --disable; assert_rc 0; assert_eq "$(pref_val "$2")" "$off" "pref after disable"
    t "already set $1"; as_root; pref "$2" "$3"; run "$1.sh" --enable; assert_rc 0; assert_out "already"; assert_not_called "--setc"; assert_no_file "$SRT_STATE_DIR/pref/$2"
done
t "shell missing: no force-stop"; as_root; rm "$MOCK_STATE/packages/com.oculus.vrshell"; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 0; assert_not_called "am force-stop"; assert_out "restart the headset UI yourself"
t "kv getc format parsed"; as_root; echo kv > "$MOCK_STATE/getc_format"; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 0; assert_eq "$(cat "$SRT_STATE_DIR/pref/panel_scaling")" false "saved"

# ===================================================== missing interfaces
echo "[missing system paths and keys]"
t "pref key missing"; as_root; run panel-scaling.sh --enable; assert_rc 6; assert_out "Cannot read preference"; assert_not_called "--setc"
t "pref key missing check"; run hulk-ui.sh --check; assert_rc 6; assert_out "cannot be read"
t "getc unsupported"; as_root; touch "$MOCK_STATE/getc_unsupported"; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 6; assert_not_called "--setc"
t "oculuspreferences missing"; as_root; del_mock oculuspreferences; run hulk-ui.sh --enable; assert_rc 6; assert_out "oculuspreferences"
t "setc ignored detected"; as_root; touch "$MOCK_STATE/setc_ignored"; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 1; assert_out "reads back as 'false'"
t "no /sys/class/leds"; as_root; run led-rainbow.sh --enable; assert_rc 6; assert_out "does not exist"
t "no /sys/class/leds check"; run led-color.sh --check; assert_rc 6; assert_out "(no "
t "only white led"; as_root; make_led white 0; run led-color.sh --enable 255 0 0; assert_rc 6; assert_out "No single 'red' LED"
assert_no_file "$SRT_STATE_DIR/led/white.brightness"
t "ambiguous red leds"; as_root; make_led red1 0; make_led red2 0; make_led green 0; make_led blue 0
run led-color.sh --enable 255 0 0; assert_rc 6; assert_eq "$(led_val red1)" 0 "red1"
t "led name override"; as_root; make_led led_r 0; make_led green 0; make_led blue 0
SRT_LED_RED=led_r run led-color.sh --enable 10 20 30; assert_rc 0; assert_eq "$(led_val led_r)" 10 "override red"
t "led max_brightness scaling"; as_root; make_led red 0 "" 1; make_led green 0 "" 1; make_led blue 0 "" 1
run led-color.sh --enable 255 100 0; assert_rc 0; assert_eq "$(led_val red)" 1 "red"; assert_eq "$(led_val green)" 0 "green"
t "battery level unreadable"; as_root; rgb_leds; del_mock dumpsys; run led-battery.sh --enable; assert_rc 6; assert_out "Cannot read the battery level"
t "floating bar no component"; as_root; run floating-bar.sh --disable; assert_rc 6; assert_out "Neither control-bar component"; assert_not_called "pm disable-user"
t "floating bar no vrshell"; as_root; rm "$MOCK_STATE/packages/com.oculus.vrshell"; run floating-bar.sh --check; assert_rc 6
t "rstest missing"; run controller-info.sh; assert_rc 6; assert_out "rstest is not present"
t "draw_frame missing"; run drawframe-rainbow.sh --check; assert_rc 6
t "perf-info empty sysfs"; run perf-info.sh; assert_rc 0; assert_out "unavailable"
t "root-status not rooted"; run root-status.sh; assert_rc 5; assert_out "NOT ROOTED"
t "root-status su denies"; add_mock su; run root-status.sh --probe-su; assert_rc 5
t "root-status su grants"; add_mock su; touch "$MOCK_STATE/su_grants"; run root-status.sh --probe-su; assert_rc 0; assert_out "ROOT AVAILABLE via su"

# ============================================================ root methods
echo "[root methods: QuestStack root shell, Magisk, KernelSU, su]"
t "magisk auto-elevates"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 0; assert_out "Asking Magisk 27.0:MAGISK:R for root"
assert_called "su -c SRT_ELEVATED=1"; assert_eq "$(pref_val panel_scaling)" true "pref via su"
assert_eq "$(cat "$SRT_STATE_DIR/pref/panel_scaling")" false "backup via su"; assert_eq "$(cat "$MOCK_STATE/uid")" 2000 "uid back"
t "magisk restore via su"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; pref hulk_x 1; pref ocui_hulk_ui_enabled true
run hulk-ui.sh --disable; run hulk-ui.sh --restore; assert_rc 0; assert_eq "$(pref_val ocui_hulk_ui_enabled)" true "restored via su"
t "su forwards args and env"; add_mock su; touch "$MOCK_STATE/su_grants"; make_led "led r" 0; make_led green 0; make_led blue 0
SRT_LED_RED="led r" run led-color.sh --enable 10 20 30; assert_rc 0; assert_eq "$(led_val "led r")" 10 "red via su"; assert_eq "$(led_val blue)" 30 "blue via su"
t "su led loop restores"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; make_led red 3; make_led green 4; make_led blue 5
run led-rainbow.sh --enable; assert_rc 0; assert_eq "$(led_val red)$(led_val green)$(led_val blue)" 345 "restored via su"
t "su dry-run does not elevate"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; pref panel_scaling false
run panel-scaling.sh --dry-run; assert_rc 0; assert_not_called "su -c"
t "su check does not elevate"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; pref panel_scaling false
run panel-scaling.sh --check; assert_rc 0; assert_not_called "su -c"
t "su denied"; add_mock su magisk; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 5; assert_out "Magisk 27.0:MAGISK:R did not grant root"; assert_eq "$(pref_val panel_scaling)" false "unchanged"
t "SRT_NO_SU respected"; add_mock su; touch "$MOCK_STATE/su_grants"; pref panel_scaling false
SRT_NO_SU=1 run panel-scaling.sh --enable; assert_rc 5; assert_out "SRT_NO_SU=1"; assert_not_called "su -c"
t "questStack root shell works"; as_root; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 0; assert_eq "$(pref_val panel_scaling)" true "pref"; assert_not_called "su "
t "unlocked no root explains"; pref panel_scaling false; run panel-scaling.sh --enable
assert_rc 5; assert_out "bootloader is unlocked"; assert_out "QuestStack's root shell is temporary"
t "locked no root"; setprop_mock ro.boot.flash.locked 1; setprop_mock ro.boot.verifiedbootstate green; pref panel_scaling false
run panel-scaling.sh --enable; assert_rc 5; assert_out "no su binary was found"
if [ "$(id -u)" != 0 ]; then
    t "root shell led write refused (SELinux)"; as_root; rgb_leds; make_led red 7 "[none]"; chmod 444 "$T/sys/sys/class/leds/red/brightness"
    run led-color.sh --enable 255 255 255; assert_rc 1; assert_out "restricted SELinux context 'u:r:shell:s0'"
    assert_out "nothing was left changed"; assert_eq "$(led_val green)" 0 "green not left changed"; assert_no_file "$SRT_STATE_DIR/led/green.brightness"
    t "magisk context write refused"; as_root; echo "u:r:magisk:s0" > "$MOCK_STATE/selinux_ctx"; rgb_leds; chmod 444 "$T/sys/sys/class/leds/green/brightness"
    run led-rainbow.sh --enable; assert_rc 1; assert_out "Even your root context was refused"; assert_no_file "$SRT_STATE_DIR/led/loop.pid"
fi
t "root-status root shell"; as_root; run root-status.sh; assert_rc 0; assert_out "ROOT SHELL without su"; assert_out "QuestStack"; assert_out "SELinux is Enforcing"
t "root-status magisk"; add_mock su magisk; run root-status.sh; assert_rc 0; assert_out "root provider:     Magisk 27.0:MAGISK:R"
t "root-status magisk probe"; add_mock su magisk; touch "$MOCK_STATE/su_grants"; run root-status.sh --probe-su; assert_rc 0; assert_out "ROOT AVAILABLE via Magisk"
t "root-status kernelsu"; add_mock su; mkdir -p "$T/sys/data/adb"; touch "$T/sys/data/adb/ksud"; run root-status.sh; assert_out "root provider:     KernelSU"
t "root-status apatch"; add_mock su; mkdir -p "$T/sys/data/adb"; touch "$T/sys/data/adb/apd"; run root-status.sh; assert_out "root provider:     APatch"
t "root-status su session"; as_root; add_mock su magisk; run root-status.sh; assert_rc 0; assert_out "ROOT (this shell is uid 0, via Magisk"
t "root-status unlocked unrooted"; run root-status.sh; assert_rc 5; assert_out "NOT ROOTED, bootloader unlocked"

# ================================================================ dry-run
echo "[dry-run behaviour]"
for spec in $PREF_FEATURES; do
    IFS=:; set -- $spec; unset IFS
    off=$( [ "$3" = true ] && echo false || echo true)
    t "dry-run $1 non-root"; pref "$2" "$off"; run "$1.sh" --dry-run
    assert_rc 0; assert_out "[dry-run] oculuspreferences --setc $2 $3"; assert_eq "$(pref_val "$2")" "$off" "pref unchanged"
    assert_no_file "$SRT_STATE_DIR/pref/$2"; assert_not_called "--setc"; assert_not_called "am force-stop"
done
t "dry-run restore"; as_root; pref panel_scaling true; mkdir -p "$SRT_STATE_DIR/pref"; echo false > "$SRT_STATE_DIR/pref/panel_scaling"
run panel-scaling.sh --restore --dry-run; assert_rc 0; assert_eq "$(pref_val panel_scaling)" true "unchanged"; assert_file "$SRT_STATE_DIR/pref/panel_scaling"
t "dry-run led color"; rgb_leds; run led-color.sh --enable 9 9 9 --dry-run; assert_rc 0; assert_out "[dry-run] echo 9 >"
assert_eq "$(led_val red)" 0 "led untouched"; assert_no_file "$SRT_STATE_DIR/led/red.brightness"
t "dry-run led rainbow"; rgb_leds; run led-rainbow.sh --dry-run; assert_rc 0; assert_out "[dry-run] echo 255 >"; assert_eq "$(led_val red)" 0 "led"
t "dry-run led battery"; rgb_leds; run led-battery.sh --dry-run; assert_rc 0; assert_out "[dry-run] echo 180 >"
t "dry-run floating bar"; echo com.oculus.panelapp.controlbar.ControlBarPanelService > "$MOCK_STATE/known_components"
run floating-bar.sh --disable --dry-run; assert_rc 0; assert_out "[dry-run] pm disable-user --user 0 com.oculus.vrshell/com.oculus.panelapp.controlbar.ControlBarPanelService"
assert_not_called "pm disable-user"
t "dry-run drawframe"; add_mock draw_frame; run drawframe-rainbow.sh --enable --dry-run; assert_rc 0; assert_out "[dry-run] draw_frame -r 255"; assert_not_called "draw_frame -r"

# ================================================================ rollback
echo "[rollback]"
t "restore exact saved value"; as_root; pref panel_scaling false
run panel-scaling.sh --enable; run panel-scaling.sh --disable; run panel-scaling.sh --enable
assert_eq "$(cat "$SRT_STATE_DIR/pref/panel_scaling")" false "first original kept"
run panel-scaling.sh --restore; assert_rc 0; assert_eq "$(pref_val panel_scaling)" false "restored"; assert_no_file "$SRT_STATE_DIR/pref/panel_scaling"
t "restore non-default original"; as_root; pref hulk_ui_dummy x; pref ocui_hulk_ui_enabled true
run hulk-ui.sh --disable; assert_eq "$(pref_val ocui_hulk_ui_enabled)" false "disabled"
run hulk-ui.sh --restore; assert_rc 0; assert_eq "$(pref_val ocui_hulk_ui_enabled)" true "restored to saved true, not assumed default"
t "restore integer value"; as_root; pref shell_teleport_anywhere 2
run teleport-anywhere.sh --enable; run teleport-anywhere.sh --restore; assert_eq "$(pref_val shell_teleport_anywhere)" 2 "integer restored"
t "restore without backup"; as_root; pref panel_scaling false; run panel-scaling.sh --restore; assert_rc 7; assert_not_called "--setc"
t "restore failure keeps backup"; as_root; pref panel_scaling false; run panel-scaling.sh --enable; touch "$MOCK_STATE/setc_ignored"
run panel-scaling.sh --restore; assert_rc 1; assert_file "$SRT_STATE_DIR/pref/panel_scaling"
t "led color restore"; as_root; make_led red 12 "none [timer] heartbeat"; make_led green 0 "[none] timer"; make_led blue 7
run led-color.sh --enable 255 0 255; assert_rc 0; assert_eq "$(led_val red)" 255 "set"; assert_eq "$(cat "$T/sys/sys/class/leds/red/trigger")" none "trigger detached"
run led-color.sh --enable 1 1 1; assert_eq "$(cat "$SRT_STATE_DIR/led/red.brightness")" 12 "original kept on 2nd change"
run led-color.sh --restore; assert_rc 0
assert_eq "$(led_val red)" 12 "red brightness"; assert_eq "$(led_val blue)" 7 "blue brightness"
assert_eq "$(cat "$T/sys/sys/class/leds/red/trigger")" timer "red trigger restored"
assert_no_file "$SRT_STATE_DIR/led/red.brightness"
t "led restore without backup"; as_root; rgb_leds; run led-color.sh --restore; assert_rc 7
t "rainbow loop restores on exit"; as_root; make_led red 3 "[none]"; make_led green 4 "[none]"; make_led blue 5 "[none]"
run led-rainbow.sh --enable; assert_rc 0; assert_out "original LED state restored"
assert_eq "$(led_val red)$(led_val green)$(led_val blue)" 345 "leds restored"; assert_no_file "$SRT_STATE_DIR/led/loop.pid"
t "battery loop restores on exit"; as_root; make_led red 1; make_led green 1; make_led blue 1
SRT_LED_MAX_CYCLES=2 run led-battery.sh --enable; assert_rc 0; assert_eq "$(led_val green)" 1 "restored"
t "disable stops background loop"; as_root; make_led red 3; make_led green 4; make_led blue 5
(cd "$T" && env -i PATH="$T/bin" MOCK_STATE="$MOCK_STATE" SRT_SYSFS_ROOT="$SRT_SYSFS_ROOT" SRT_STATE_DIR="$SRT_STATE_DIR" \
    SRT_LED_STEP_DELAY=0.05 SRT_LED_MAX_CYCLES=0 "$TEST_SHELL" "$Q1/led-rainbow.sh" --enable >/dev/null 2>&1 &)
i=0; while [ ! -f "$SRT_STATE_DIR/led/loop.pid" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
assert_file "$SRT_STATE_DIR/led/loop.pid"
run led-color.sh --enable 1 1 1; assert_rc 1; assert_out "LED loop is running"
run led-rainbow.sh --disable; assert_rc 0; assert_out "Stopping LED loop"
i=0; while [ -f "$SRT_STATE_DIR/led/loop.pid" ] && [ $i -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
assert_no_file "$SRT_STATE_DIR/led/loop.pid"
assert_eq "$(led_val red)$(led_val green)$(led_val blue)" 345 "restored after --disable"
t "floating bar restore default"; as_root; echo com.oculus.panelapp.controlbar.ControlBarPanelService > "$MOCK_STATE/known_components"
run floating-bar.sh --disable; assert_rc 0; assert_called "pm disable-user --user 0 com.oculus.vrshell/com.oculus.panelapp.controlbar.ControlBarPanelService"
run floating-bar.sh --check; assert_out "State: disabled"
run floating-bar.sh --restore; assert_rc 0; assert_called "pm default-state --user 0 com.oculus.vrshell/com.oculus.panelapp.controlbar.ControlBarPanelService"
assert_no_file "$MOCK_STATE/components/com.oculus.panelapp.controlbar.ControlBarPanelService"
t "floating bar restore explicit enabled"; as_root; echo com.oculus.panelapp.controlbar.ControlBarActivity > "$MOCK_STATE/known_components"
mkdir -p "$MOCK_STATE/components"; echo enabled > "$MOCK_STATE/components/com.oculus.panelapp.controlbar.ControlBarActivity"
run floating-bar.sh --disable; run floating-bar.sh --restore; assert_rc 0
assert_eq "$(cat "$MOCK_STATE/components/com.oculus.panelapp.controlbar.ControlBarActivity")" enabled "restored to enabled"
t "floating bar restore without backup"; as_root; echo com.oculus.panelapp.controlbar.ControlBarActivity > "$MOCK_STATE/known_components"
run floating-bar.sh --restore; assert_rc 7

# ============================================================== utilities
echo "[utilities]"
t "drawframe runs and cleans up"; add_mock draw_frame; SRT_DRAWFRAME_HOLD=0.3 run drawframe-rainbow.sh --enable; assert_rc 0
assert_called "draw_frame -r 255"; assert_called "draw_frame -b 255"
t "perf-info with sysfs"; mkdir -p "$T/sys/proc" "$T/sys/sys/devices/system/cpu/cpu0/cpufreq" "$T/sys/sys/class/thermal/thermal_zone0"
echo "0.5 0.4 0.3 1/100 42" > "$T/sys/proc/loadavg"; echo 1900800 > "$T/sys/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"
echo 41000 > "$T/sys/sys/class/thermal/thermal_zone0/temp"; echo tsens_tz_sensor0 > "$T/sys/sys/class/thermal/thermal_zone0/type"
run perf-info.sh; assert_rc 0; assert_out "cur=1900800"; assert_out "tsens_tz_sensor0"
t "compat-report quest1"; add_mock rstest; rgb_leds; pref panel_scaling false
run compat-report.sh; assert_rc 0; assert_out "panel-scaling        interface present"; assert_out "hulk-ui              UNAVAILABLE"
assert_out "Unsupported on Quest 1"; assert_not_called "--setc"; assert_not_called "pm disable"
t "compat-report quest2 stops"; setprop_mock ro.product.device eureka; setprop_mock ro.product.vendor.device eureka; setprop_mock ro.hardware eureka
run compat-report.sh; assert_rc 3

# ================================================================ summary
echo
echo "Passed: $PASS  Failed: $FAIL  (shell: $TEST_SHELL)"
if [ "$FAIL" -gt 0 ]; then printf 'Failures:%s\n' "$FAILED"; exit 1; fi
exit 0
