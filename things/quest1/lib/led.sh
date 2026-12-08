# shellcheck shell=sh
# LED helpers for the Quest 1 status LED.
#
# Upstream FreeXR writes /sys/class/leds/{red,green,blue}/brightness on
# Quest 2/3. Nobody has published the LED class names of a Quest 1, and its
# vendor image ships an Oculus light HAL (vendor.oculus.hardware.light@2.0),
# so nothing here assumes a path. srt_led_detect looks at what the kernel
# actually exposes under /sys/class/leds and only accepts one red, one green
# and one blue LED with a writable brightness file.
#
# Only LED class files (brightness, trigger) are ever written. Nothing under
# /sys/class/power_supply, charger or thermal nodes is written.
#
# Overrides: SRT_LED_RED / SRT_LED_GREEN / SRT_LED_BLUE = LED class names,
# for headsets whose names the auto-detection does not pick up.

srt_led_dir() { srt_sys /sys/class/leds; }

# Prints the one LED name matching a colour, or fails on 0 or >1 matches.
srt_led_find() { # colour
    _d=$(srt_led_dir)
    _found=""
    _n=0
    for _p in "$_d"/*; do
        [ -e "$_p" ] || continue
        _name=$(basename "$_p")
        case "$_name" in
            "$1"|*"$1"*)
                if [ "$_name" = "$1" ]; then _found=$_name; _n=1; break; fi
                _found=$_name; _n=$((_n + 1)) ;;
        esac
    done
    [ "$_n" = 1 ] || return 1
    printf '%s' "$_found"
}

# Sets SRT_LED_R/G/B and their max brightness, or returns 1 with a reason in
# SRT_LED_WHY.
srt_led_detect() {
    SRT_LED_WHY=""
    if [ ! -d "$(srt_led_dir)" ]; then
        SRT_LED_WHY="$(srt_led_dir) does not exist on this headset."
        return 1
    fi
    for _c in red green blue; do
        case $_c in
            red) _o=${SRT_LED_RED:-} ;;
            green) _o=${SRT_LED_GREEN:-} ;;
            blue) _o=${SRT_LED_BLUE:-} ;;
        esac
        if [ -n "$_o" ]; then _l=$_o; else _l=$(srt_led_find "$_c") || _l=""; fi
        if [ -z "$_l" ]; then
            SRT_LED_WHY="No single '$_c' LED found under $(srt_led_dir) (set SRT_LED_$(echo $_c | tr 'a-z' 'A-Z') to its name if it uses a different one)."
            return 1
        fi
        _b="$(srt_led_dir)/$_l/brightness"
        if [ ! -f "$_b" ]; then
            SRT_LED_WHY="$_b does not exist."
            return 1
        fi
        _m=$(cat "$(srt_led_dir)/$_l/max_brightness" 2>/dev/null) || _m=255
        case "$_m" in ''|*[!0-9]*|0) _m=255 ;; esac
        case $_c in
            red) SRT_LED_R=$_l; SRT_LED_RMAX=$_m ;;
            green) SRT_LED_G=$_l; SRT_LED_GMAX=$_m ;;
            blue) SRT_LED_B=$_l; SRT_LED_BMAX=$_m ;;
        esac
    done
    return 0
}

srt_led_list() {
    _d=$(srt_led_dir)
    if [ ! -d "$_d" ]; then echo "  (no $_d)"; return 0; fi
    _any=0
    for _p in "$_d"/*; do
        [ -e "$_p" ] || continue
        _any=1
        printf '  %-24s brightness=%s max=%s trigger=%s\n' "$(basename "$_p")" \
            "$(cat "$_p/brightness" 2>/dev/null || echo '?')" \
            "$(cat "$_p/max_brightness" 2>/dev/null || echo '?')" \
            "$(srt_led_trigger_of "$(basename "$_p")")"
    done
    [ "$_any" = 1 ] || echo "  (empty)"
}

# Active trigger: the [bracketed] word of the trigger file, or "none".
srt_led_trigger_of() { # led
    _t=$(cat "$(srt_led_dir)/$1/trigger" 2>/dev/null) || { echo "n/a"; return 0; }
    _sel=$(printf '%s\n' "$_t" | tr ' ' '\n' | sed -n 's/^\[\(.*\)\]$/\1/p')
    printf '%s' "${_sel:-none}"
}

srt_led_require() {
    srt_led_detect || srt_die "$SRT_E_UNAVAILABLE" "No usable RGB status LED interface: $SRT_LED_WHY Run led-rainbow.sh --check to list what this headset exposes."
}

# Save brightness and trigger of the three LEDs (first time only).
srt_led_backup() {
    for _l in "$SRT_LED_R" "$SRT_LED_G" "$SRT_LED_B"; do
        srt_backup_save led "$_l.brightness" "$(srt_trim "$(cat "$(srt_led_dir)/$_l/brightness")")"
        srt_backup_save led "$_l.trigger" "$(srt_led_trigger_of "$_l")"
    done
}

srt_led_has_backup() { srt_backup_exists led "$SRT_LED_R.brightness"; }

srt_led_restore() {
    srt_led_has_backup || return "$SRT_E_NOBACKUP"
    for _l in "$SRT_LED_R" "$SRT_LED_G" "$SRT_LED_B"; do
        _tf="$(srt_led_dir)/$_l/trigger"
        if srt_backup_exists led "$_l.trigger"; then
            _t=$(srt_backup_read led "$_l.trigger")
            if [ -f "$_tf" ] && [ "$_t" != "n/a" ]; then
                srt_write "$_t" "$_tf" 2>/dev/null || srt_warn "Could not restore trigger '$_t' on $_l."
            fi
        fi
        if srt_backup_exists led "$_l.brightness"; then
            srt_write "$(srt_backup_read led "$_l.brightness")" "$(srt_led_dir)/$_l/brightness" \
                || srt_warn "Could not restore brightness on $_l."
        fi
        srt_backup_clear led "$_l.brightness"
        srt_backup_clear led "$_l.trigger"
    done
    srt_info "LEDs restored to their saved brightness and trigger. The light HAL may also take control again on the next charge/power event."
    return 0
}

# Detach kernel triggers so manual brightness sticks.
srt_led_take() {
    for _l in "$SRT_LED_R" "$SRT_LED_G" "$SRT_LED_B"; do
        [ -f "$(srt_led_dir)/$_l/trigger" ] && srt_write none "$(srt_led_dir)/$_l/trigger" 2>/dev/null
    done
    return 0
}

srt_clamp255() {
    case "$1" in ''|*[!0-9]*) echo 0; return ;; esac
    if [ "$1" -gt 255 ]; then echo 255; else echo "$1"; fi
}

# set_rgb r g b, each 0..255, scaled to each LED's max_brightness.
srt_led_set() {
    _r=$(( $(srt_clamp255 "$1") * SRT_LED_RMAX / 255 ))
    _g=$(( $(srt_clamp255 "$2") * SRT_LED_GMAX / 255 ))
    _bb=$(( $(srt_clamp255 "$3") * SRT_LED_BMAX / 255 ))
    srt_write "$_r" "$(srt_led_dir)/$SRT_LED_R/brightness" || return 1
    srt_write "$_g" "$(srt_led_dir)/$SRT_LED_G/brightness" || return 1
    srt_write "$_bb" "$(srt_led_dir)/$SRT_LED_B/brightness" || return 1
}

# First write of a session: if the kernel/SELinux refuses it, put back what
# was saved and stop, instead of looping over writes that do nothing.
srt_led_first_set() {
    srt_led_set "$@" && return 0
    [ "$SRT_DRY_RUN" = 1 ] || rm -f "$(srt_led_pidfile)"
    srt_led_restore >/dev/null 2>&1 || true
    srt_die "$SRT_E_GENERAL" "The LED write was refused, so nothing was left changed."
}

# ------------------------------------------------------ background loops
srt_led_pidfile() { printf '%s/led/loop.pid' "$SRT_STATE_DIR"; }

srt_led_loop_running() {
    _pf=$(srt_led_pidfile)
    [ -f "$_pf" ] || return 1
    _pid=$(cat "$_pf")
    case "$_pid" in ''|*[!0-9]*) return 1 ;; esac
    kill -0 "$_pid" 2>/dev/null
}

srt_led_loop_start() {
    if srt_led_loop_running; then
        srt_die "$SRT_E_GENERAL" "Another LED loop is already running (pid $(cat "$(srt_led_pidfile)")). Stop it with --disable first."
    fi
    if [ "$SRT_DRY_RUN" != 1 ]; then
        mkdir -p "$SRT_STATE_DIR/led"
        echo $$ > "$(srt_led_pidfile)"
    fi
    trap 'srt_led_loop_end; exit 0' INT TERM HUP
}

srt_led_loop_end() {
    trap - INT TERM HUP
    [ "$SRT_DRY_RUN" = 1 ] && return 0
    rm -f "$(srt_led_pidfile)"
    srt_led_restore >/dev/null 2>&1 || true
    srt_info "LED loop stopped; original LED state restored."
}

srt_led_loop_stop() {
    if srt_led_loop_running; then
        _pid=$(cat "$(srt_led_pidfile)")
        srt_info "Stopping LED loop (pid $_pid)."
        srt_run kill "$_pid"
        _i=0
        while [ "$SRT_DRY_RUN" != 1 ] && kill -0 "$_pid" 2>/dev/null && [ "$_i" -lt 20 ]; do
            sleep 1; _i=$((_i + 1))
        done
    else
        srt_info "No LED loop is running."
        [ "$SRT_DRY_RUN" = 1 ] || rm -f "$(srt_led_pidfile)"
    fi
}

srt_led_check() {
    srt_info "LED class devices on this headset:"
    srt_led_list
    if srt_led_detect; then
        srt_info "Using: red=$SRT_LED_R (max $SRT_LED_RMAX) green=$SRT_LED_G (max $SRT_LED_GMAX) blue=$SRT_LED_B (max $SRT_LED_BMAX)"
    else
        srt_info "No usable RGB LED: $SRT_LED_WHY"
        return "$SRT_E_UNAVAILABLE"
    fi
    if srt_led_loop_running; then srt_info "LED loop running: pid $(cat "$(srt_led_pidfile)")"; else srt_info "LED loop running: no"; fi
    if srt_led_has_backup; then srt_info "Saved original LED state: yes"; else srt_info "Saved original LED state: no"; fi
    srt_is_root || srt_info "Not root: writing LEDs needs a root shell."
    return 0
}
