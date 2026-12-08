# Quest 1 compatibility report

_Last updated: 2026-12-08 · Applies to: original Oculus Quest (2019), codename `monterey`_

## How to read this report
- **Working**: confirmed on a real Quest 1, with evidence linked here.
- **Partially supported**: confirmed on a real Quest 1, with documented limits.
- **Requires existing root**: ported and implemented, needs a headset that is already
  rooted, **not yet confirmed on hardware**.
- **Untested**: ported and implemented, no root needed, **not yet confirmed on hardware**.
- **Unsupported on Quest 1**: not ported, with the reason given.

**No script in this edition has been run on a physical Quest 1 yet.** That is why the
Working and Partially supported categories are empty. Every implemented script
passes the automated test suite, which runs against mocked Android commands on a
computer (see [Testing](#testing)). That proves the script logic, not the headset
behaviour. Send `compat-report.sh` output from a real headset to move a feature up.

## Target platform facts used
Taken from public `getprop` output of a Quest 1 on final firmware
([QuestStack issue #4](https://github.com/starseed12345/QuestStack/issues/4)):

| Property | Value |
|---|---|
| `ro.product.device` / `ro.product.vendor.device` / `ro.hardware` | `monterey` |
| `ro.product.vendor.model` | `Quest` |
| `ro.build.version.release` / `.sdk` | `10` / `29` |
| `ro.build.version.incremental` | `49845030443200410` (final firmware, per community sources) |
| SoC / ABI | Snapdragon 835 (MSM8998), arm64 |
| LED HAL | `vendor.oculus.hardware.light@2.0` |

The scripts reject other devices (exit 3) and any API other than 29 (exit 4). Any
build other than `49845030443200410` only produces a warning, because every feature
also checks for its own interfaces.

## Feature table

| Feature | Quest 1 script | Category | Root | Interfaces checked before acting |
|---|---|---|---|---|
| Rainbow LED | `led-rainbow.sh` | Requires existing root | yes | RGB LED class devices under `/sys/class/leds` |
| Battery-level LED | `led-battery.sh` | Requires existing root | yes | the same LEDs, plus `power_supply/battery/capacity` or `dumpsys battery` |
| Custom LED colour | `led-color.sh` | Requires existing root | yes | the same LEDs |
| Panel scaling | `panel-scaling.sh` | Requires existing root | yes | `oculuspreferences`, readable key `panel_scaling` |
| Infinite floating panels | `infinite-panels.sh` | Requires existing root | yes | key `debug_infinite_spatial_panels_enabled` |
| Hulk UI | `hulk-ui.sh` | Requires existing root | yes | key `ocui_hulk_ui_enabled` |
| Teleport anywhere (home) | `teleport-anywhere.sh` | Requires existing root | yes | key `shell_teleport_anywhere` |
| No controller requirement | `no-controller-join.sh` | Requires existing root | yes | key `vrshell_skip_launchcheck_requires_controllers_enabled` |
| Void / immersive transition | `void-transition.sh` | Requires existing root | yes | key `shell_immersive_transitions_enabled` |
| Floating bar under apps | `floating-bar.sh` | Requires existing root | yes | `pm`, `dumpsys`, a ControlBar component listed for `com.oculus.vrshell` |
| Rainbow draw_frame | `drawframe-rainbow.sh` | Untested | no | `draw_frame` binary |
| Controller info | `controller-info.sh` | Untested | no | `rstest` binary |
| Battery diagnostics | `battery-info.sh` | Untested | no | read-only sysfs and `dumpsys` |
| Device info / detection | `detect-device.sh` | Untested | no | `getprop` |
| Root-status detection | `root-status.sh` | Untested | no | `id -u`/`-Z`, `su`, `magisk`, `ksud`, `apd`, `/data/adb`, boot props, `getenforce` |
| Performance diagnostics | `perf-info.sh` | Untested | no | `/proc`, cpufreq, thermal, kgsl |
| Firmware compatibility report | `compat-report.sh` | Untested | no | everything above, read-only |
| Navigator background fog | — | Unsupported on Quest 1 | | no Navigator in Quest 1 shell |
| Rebootless UI switching | — | Unsupported on Quest 1 | | needs Navigator |
| Dock Editor | — | Unsupported on Quest 1 | | Quest 2/3 Dock APK |
| Replace report keybind | — | Unsupported on Quest 1 | | disables reporting UI; excluded by policy |
| Dogfood Hub | — | Unsupported on Quest 1 | | build-type spoofing and trusted-user override; excluded by policy |
| Home visual customisation, window placement, accessibility/dev settings | — | Unsupported on Quest 1 | | no verified Quest 1 interface |

Reasons for each unsupported row: [unsupported.md](unsupported.md).

## Open questions only a headset can answer
1. Does the Quest 1 `oculuspreferences` support `--getc`? If not, every preference
   feature reports "cannot read" and changes nothing. That is safe, but it means
   those features are unavailable.
2. Which preference keys exist in the final Quest 1 shell?
3. What are the LED class names, and does the light HAL immediately overwrite manual
   brightness writes?
4. Which ControlBar component, if any, is in the Quest 1 `com.oculus.vrshell`?
5. Are `rstest` and `draw_frame` present in the Quest 1 system image?
6. Does QuestStack's root shell keep the `u:r:shell:s0` SELinux context, and does that
   block LED writes or `oculuspreferences`?

## Testing
`tests/run-tests.sh [shell]` runs 434 assertions against mocks of `getprop`, `id`,
`getenforce`, `oculuspreferences`, `am`, `pm`, `dumpsys`, `rstest`, `draw_frame`, `magisk` and `su`, using a
fake sysfs tree. The sandbox `PATH` contains only those mocks and basic tools, so
nothing on the host can leak in. It covers:
syntax, `--help`/bad options, device detection (Quest 1, Quest 2/3, missing
`getprop`), unsupported firmware (API 25, unreadable API, non-reference build),
non-root refusal, root writes, root methods (QuestStack-style root shell, Magisk/KernelSU/APatch auto-`su` with argument and environment forwarding, su refused, `SRT_NO_SU`, unlocked-but-unrooted, SELinux-refused writes), missing keys/tools/sysfs paths, `--dry-run` making no
changes, rollback to the exact saved value (booleans, a non-default original,
integers, LED brightness and trigger, component `default` vs `enabled` state), loop
stop/restore, and read-only utilities.

Verified locally on macOS with `/bin/sh`, `dash`, `bash` and `mksh` (mksh is the
shell behind the headset's `/system/bin/sh`), plus `shellcheck -s sh`, all clean.
GitHub Actions runs the same suite on Ubuntu (dash, bash, mksh) and macOS (sh, bash).
