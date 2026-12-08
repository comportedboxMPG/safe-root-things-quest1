# Utilities (Quest 1) — all read-only

| Script | What it reads | Root |
|---|---|---|
| [`detect-device.sh`](../detect-device.sh) | device and model props, Android version/API, build, root state, available commands, `/sys/class/{leds,thermal}`, `power_supply/battery`, `vrshell`/`systemux` packages. Exit 0 only on a Quest 1 with API 29 | no |
| [`root-status.sh`](../root-status.sh) | uid, `su`/`magisk` presence, `ro.boot.flash.locked`, `ro.boot.verifiedbootstate`, `ro.build.type`, SELinux mode. `--probe-su` runs `su -c id -u` (Magisk may prompt you in the headset) | no |
| [`battery-info.sh`](../battery-info.sh) | each `/sys/class/power_supply/*` status/capacity/temp/voltage/current file that exists, plus `dumpsys battery` | no |
| [`controller-info.sh`](../controller-info.sh) | `rstest info` (upstream `controllerinfo.md`). If `rstest` is missing it exits 6; it does not guess another tool | no |
| [`perf-info.sh`](../perf-info.sh) | `/proc/loadavg`, `/proc/meminfo`, per-CPU `cpufreq`, thermal zones, Adreno `kgsl-3d0` busy/clock (where exposed) | no |
| [`compat-report.sh`](../compat-report.sh) | runs `detect-device.sh`, then every feature's `--check`. Prints one verdict per feature | no |

None of these write anything. Please attach `compat-report.sh` output to issues, so
features can move out of "Untested" based on real headset results.
