#!/system/bin/sh
# Safe Root Things — Quest 1 Edition
# Performance diagnostics from standard Linux interfaces. Read-only.
SRT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib/common.sh
. "$SRT_DIR/lib/common.sh"
case "${1:-}" in ''|--check) ;; --help) echo "Usage: sh $(basename "$0") [--check | --help]   (read-only)"; exit 0 ;; *) srt_err "Unknown option: $1"; exit "$SRT_E_USAGE" ;; esac
srt_require_quest1

echo "== Load"
cat "$(srt_sys /proc/loadavg)" 2>/dev/null || echo "  unavailable"
echo "== Memory"
grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' "$(srt_sys /proc/meminfo)" 2>/dev/null || echo "  unavailable"
echo "== CPU frequency (kHz)"
any=0
for c in "$(srt_sys /sys/devices/system/cpu)"/cpu[0-9]*; do
    f="$c/cpufreq/scaling_cur_freq"
    [ -r "$f" ] || continue
    any=1
    printf '  %-6s cur=%s max=%s gov=%s\n' "$(basename "$c")" "$(cat "$f")"         "$(cat "$c/cpufreq/scaling_max_freq" 2>/dev/null || echo ?)"         "$(cat "$c/cpufreq/scaling_governor" 2>/dev/null || echo ?)"
done
[ "$any" = 1 ] || echo "  unavailable"
echo "== Thermal zones"
any=0
for z in "$(srt_sys /sys/class/thermal)"/thermal_zone*; do
    [ -r "$z/temp" ] || continue
    any=1
    printf '  %-28s %s\n' "$(cat "$z/type" 2>/dev/null || basename "$z")" "$(cat "$z/temp" 2>/dev/null)"
done
[ "$any" = 1 ] || echo "  unavailable"
echo "== GPU (Adreno kgsl, if exposed)"
g=$(srt_sys /sys/class/kgsl/kgsl-3d0)
if [ -d "$g" ]; then
    for f in gpu_busy_percentage gpuclk max_gpuclk; do [ -r "$g/$f" ] && printf '  %-22s %s\n' "$f" "$(cat "$g/$f")"; done
else
    echo "  unavailable"
fi
