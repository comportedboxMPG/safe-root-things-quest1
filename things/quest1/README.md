# Quest 1 scripts

Everything in this folder targets the original Oculus Quest (`monterey`, Android 10 /
API 29). For the full compatibility report see [docs/COMPATIBILITY.md](docs/COMPATIBILITY.md).

## Install
Copy the whole folder (scripts need `lib/`), then run scripts with `sh`.
That way you do not need `chmod`.
```sh
adb push things/quest1 /data/local/tmp/srt-quest1
adb shell
cd /data/local/tmp/srt-quest1
sh detect-device.sh          # first, always
sh compat-report.sh          # read-only check of every feature
```
Root-only actions work from a QuestStack root shell directly. With Magisk, KernelSU,
APatch or another `su`, they call `su` for you; accept the prompt in the headset.
Set `SRT_NO_SU=1` to stop that. See [docs/root-support.md](docs/root-support.md).

## Common options
| Option | Meaning |
|---|---|
| `--check` | Read-only status. Never needs root. |
| `--dry-run` | Print every command/write instead of running it. On its own it previews `--enable`. Works without root. |
| `--enable` / `--disable` | Change the setting. The original value is saved the first time only. |
| `--restore` | Put back the exact saved original value, then delete the backup. |
| `--help` | Usage. |

Each script accepts only the options that make sense for it, and rejects the others
with exit 2.

## Backups
Originals are stored in `/data/local/tmp/srt-quest1/state/`:
`pref/<key>`, `led/<led>.brightness`, `led/<led>.trigger`, `component/floating-bar.<class>`.
Running `--enable` twice never overwrites the first saved original. Deleting this
folder loses the ability to `--restore`, so restore first.

## Exit codes
| Code | Meaning |
|---|---|
| 0 | OK |
| 1 | the command ran but failed or did not take effect (for example, a write refused by SELinux) |
| 2 | bad option |
| 3 | not an original Quest (monterey) |
| 4 | unsupported firmware (not Android 10 / API 29) |
| 5 | needs root, or su refused |
| 6 | interface, command or key missing on this headset (nothing changed) |
| 7 | `--restore` with no saved original |

## What these scripts never do
No reboots (some features restart `com.oculus.vrshell`, which is just the shell UI).
No writes to boot, vbmeta, kernel or firmware partitions. No root exploits. No changes
to accounts, entitlements, telemetry, reporting or Guardian. No writes to
charger/power_supply/thermal nodes.

## Feature docs
[LEDs](docs/leds.md) · [Panel scaling](docs/panel-scaling.md) · [Infinite panels](docs/infinite-panels.md) ·
[Hulk UI](docs/hulk-ui.md) · [Teleport anywhere](docs/teleport-anywhere.md) ·
[No controller requirement](docs/no-controller-join.md) · [Void transition](docs/void-transition.md) ·
[Floating bar](docs/floating-bar.md) · [Root support](docs/root-support.md) · [draw_frame](docs/drawframe.md) · [Utilities](docs/utilities.md) ·
[Not ported](docs/unsupported.md)
