# Safe Root Things — Quest 1 Edition

**FreeXR Safe Root Things, adapted for the original Oculus Quest (2019).**

Maintained by [comportedboxMPG](https://github.com/comportedboxMPG). This is a fork of
[FreeXR/safe-root-things](https://github.com/FreeXR/safe-root-things). All original
features, research and commands come from the FreeXR developers and contributors,
including Toastconcern, ilovecats4606, developerman9876, SophiaSPRKLZ and zhuowei.
The upstream files are kept unchanged in [`things/`](things/).

> **Honest status:** nothing in the Quest 1 edition has been run on a physical
> Quest 1 yet. All scripts pass an automated test suite against mocked Android
> commands. Every script checks the real headset before changing anything, and
> refuses (without changing anything) when an interface is missing. Run
> `compat-report.sh` and open an issue with the output to help confirm features.

## Target
| | |
|---|---|
| Headset | original Oculus Quest (2019), codename `monterey` |
| SoC / arch | Snapdragon 835, ARM64 |
| OS | Android 10 (API 29), final Quest 1 firmware (`49845030443200410` is the reference build) |
| Not for | Quest 2 (`hollywood`), Quest 3 (`eureka`), Quest Pro, Quest 3S (`panther`). Use upstream for those. |

## Prerequisites
- A Quest 1 on final firmware, with developer mode and USB debugging enabled, and `adb`
  on your computer.
- **Read-only utilities** need only `adb shell`.
- **Setting changes need a headset that is already rooted.** Supported:
  - a **QuestStack** root shell (`adb shell` is uid 0; temporary, ends at reboot)
  - **Magisk**, **KernelSU** or **APatch**: scripts call `su` for you, so accept the
    prompt in the headset
  - any other `su`

  See [root support](things/quest1/docs/root-support.md). This project does not
  include or run root exploits, unlock bootloaders or patch firmware. Use
  [QuestStack](https://github.com/starseed12345/QuestStack) or Magisk themselves for
  that.

## Quick start
```sh
adb push things/quest1 /data/local/tmp/srt-quest1
adb shell
cd /data/local/tmp/srt-quest1
sh detect-device.sh        # confirms Quest 1, Android 10, root state, tools
sh compat-report.sh        # read-only check of every feature on YOUR headset
sh root-status.sh          # QuestStack root shell / Magisk / KernelSU / APatch?
sh panel-scaling.sh --dry-run
sh panel-scaling.sh --enable    # with Magisk etc. this calls su for you
sh panel-scaling.sh --enable
sh panel-scaling.sh --restore
```
Every setting script supports `--check`, `--dry-run`, `--restore` and `--help`, plus
`--enable`/`--disable` where they make sense. Details, backups and exit codes:
[things/quest1/README.md](things/quest1/README.md).

## Compatibility
Full report: [things/quest1/docs/COMPATIBILITY.md](things/quest1/docs/COMPATIBILITY.md).

### Working
_None yet._ No feature has been confirmed on a physical Quest 1.

### Partially supported
_None yet._ For the same reason.

### Requires existing root (ported, untested on hardware)
| Feature | Script | Docs | Upstream source |
|---|---|---|---|
| Rainbow LED | [`led-rainbow.sh`](things/quest1/led-rainbow.sh) | [leds](things/quest1/docs/leds.md) | [`colours.sh`](things/colours.sh) |
| Battery-level LED | [`led-battery.sh`](things/quest1/led-battery.sh) | [leds](things/quest1/docs/leds.md) | [`powerindicatorled.sh`](things/powerindicatorled.sh) |
| Custom LED colour | [`led-color.sh`](things/quest1/led-color.sh) | [leds](things/quest1/docs/leds.md) | new, based on `colours.sh` |
| Panel scaling | [`panel-scaling.sh`](things/quest1/panel-scaling.sh) | [doc](things/quest1/docs/panel-scaling.md) | [`fixed_panels.md`](things/fixed_panels.md) |
| Infinite floating panels | [`infinite-panels.sh`](things/quest1/infinite-panels.sh) | [doc](things/quest1/docs/infinite-panels.md) | [`infinitefloatingpanels.md`](things/infinitefloatingpanels.md) |
| Hulk UI | [`hulk-ui.sh`](things/quest1/hulk-ui.sh) | [doc](things/quest1/docs/hulk-ui.md) | [`hulkui.md`](things/hulkui.md) |
| Teleport anywhere (home) | [`teleport-anywhere.sh`](things/quest1/teleport-anywhere.sh) | [doc](things/quest1/docs/teleport-anywhere.md) | [`disable_teleport_limit_in_home_environment.md`](things/disable_teleport_limit_in_home_environment.md) |
| No controller requirement | [`no-controller-join.sh`](things/quest1/no-controller-join.sh) | [doc](things/quest1/docs/no-controller-join.md) | [`nocontrollerjoin.md`](things/nocontrollerjoin.md) |
| Void transition | [`void-transition.sh`](things/quest1/void-transition.sh) | [doc](things/quest1/docs/void-transition.md) | [`voidtransition.md`](things/voidtransition.md) |
| Floating bar under apps | [`floating-bar.sh`](things/quest1/floating-bar.sh) | [doc](things/quest1/docs/floating-bar.md) | [`floatingbar.md`](things/floatingbar.md) |

### Untested (no root needed)
| Feature | Script | Docs | Upstream source |
|---|---|---|---|
| Device detection / info | [`detect-device.sh`](things/quest1/detect-device.sh) | [utilities](things/quest1/docs/utilities.md) | new |
| Firmware compatibility report | [`compat-report.sh`](things/quest1/compat-report.sh) | [utilities](things/quest1/docs/utilities.md) | new |
| Root-status detection (QuestStack, Magisk, KernelSU, APatch, su) | [`root-status.sh`](things/quest1/root-status.sh) | [root support](things/quest1/docs/root-support.md) | new |
| Battery diagnostics | [`battery-info.sh`](things/quest1/battery-info.sh) | [utilities](things/quest1/docs/utilities.md) | new |
| Performance diagnostics | [`perf-info.sh`](things/quest1/perf-info.sh) | [utilities](things/quest1/docs/utilities.md) | new |
| Controller info | [`controller-info.sh`](things/quest1/controller-info.sh) | [utilities](things/quest1/docs/utilities.md) | [`controllerinfo.md`](things/controllerinfo.md) |
| Rainbow draw_frame | [`drawframe-rainbow.sh`](things/quest1/drawframe-rainbow.sh) | [doc](things/quest1/docs/drawframe.md) | [`drawframe.md`](things/drawframe.md) |

### Unsupported on Quest 1
| Upstream feature | Reason |
|---|---|
| [Navigator fog](things/navigator_background_fog.md) | Quest 1 shell has no Navigator |
| [Rebootless UI switching](things/rebootlessuiswitching.md) | Navigator ↔ Dock switch; no Navigator on Quest 1 |
| [Dock Editor](https://github.com/Lumince/DockEditor) | APK for the Quest 2/3 Dock; not installed on Quest 1 |
| [Replace report keybind](things/reporttolibrary.md) | disables the reporting UI; excluded by this port's safety policy |
| [Dogfood Hub](things/dogfood_hub.md) | spoofs build type and trusted-user state; excluded by safety policy |
| Home visual customisation, window placement, accessibility/dev settings | no verified Quest 1 interface; not guessed |

Details: [things/quest1/docs/unsupported.md](things/quest1/docs/unsupported.md).

## Restoring
- **Preference features:** `sh <feature>.sh --restore` writes back the exact value
  saved before your first change (`/data/local/tmp/srt-quest1/state/pref/<key>`).
  Manual fallback: `oculuspreferences --setc <key> <saved value>`, then
  `am force-stop com.oculus.vrshell`.
- **LEDs:** Ctrl+C, `--disable` (loops) or `--restore` put back each LED's saved
  brightness and trigger. A reboot also returns the LED to the system.
- **Floating bar:** `sh floating-bar.sh --restore` puts back the component's saved
  state. `default` is restored with `pm default-state`.
- Restore **before** deleting `/data/local/tmp/srt-quest1`, or a factory reset loses
  the saved originals.
- The scripts never reboot the headset. A shell restart (`am force-stop
  com.oculus.vrshell`) happens only where the setting needs it.

## Tests
```sh
sh tests/run-tests.sh            # /bin/sh
sh tests/run-tests.sh mksh       # the headset's shell
```
These run on macOS or Linux with mocked Android commands. No headset is needed, and
the results say nothing about real hardware. CI: [`.github/workflows/tests.yml`](.github/workflows/tests.yml).

## Upstream feature list (Quest 2/3)
The original FreeXR guides and scripts for `eureka`/`panther` are kept unchanged in
[`things/`](things/). Use them only on the devices upstream lists.

## License and credits
Upstream FreeXR/safe-root-things had no license file at the time of this fork
(2026-12-07), so no license terms could be carried over. The upstream files are kept
unchanged, with full credit to the FreeXR developers. This fork adds no license of
its own over upstream material. If upstream adds a license, it applies to the
upstream files here. Quest 1 device facts come from public community reports (see
the compatibility report).
