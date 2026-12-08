# Status LED: rainbow, battery level, custom colour (Quest 1)

**Scripts:** [`led-rainbow.sh`](../led-rainbow.sh), [`led-battery.sh`](../led-battery.sh), [`led-color.sh`](../led-color.sh)
**Upstream:** [`things/colours.sh`](../../colours.sh), [`things/powerindicatorled.sh`](../../powerindicatorled.sh) (kept unchanged)
**Status:** Untested on hardware · **Needs:** existing root ([QuestStack, Magisk, KernelSU, APatch](root-support.md)), kernel LED class devices for red/green/blue

If SELinux refuses the first write (possible in a QuestStack root shell), the script restores the LED and explains why. See [root-support.md](root-support.md#selinux).

## What is known about the Quest 1 LED
- Upstream writes `/sys/class/leds/{red,green,blue}/brightness` on Quest 2/3.
- No published source gives the LED class names on a Quest 1. Its vendor image
  includes an Oculus light HAL (`vendor.oculus.hardware.light@2.0`), so the stock
  LED colours come from that service.
- So the scripts **do not assume any path**. They list `/sys/class/leds`, need
  exactly one LED whose name matches each of red, green and blue, and need each to
  have a `brightness` file. Values are scaled to each LED's `max_brightness`.
- If your headset uses other names, run `led-rainbow.sh --check`, then set
  `SRT_LED_RED`, `SRT_LED_GREEN` and `SRT_LED_BLUE` to those names.

## Safety
Only `brightness` and `trigger` files under `/sys/class/leds/<led>/` are written.
Nothing under `/sys/class/power_supply`, charger or thermal nodes is written.
The battery level is only read, from `power_supply/battery/capacity`, falling back
to `dumpsys battery`. While a script controls the LED, it does not show the stock
charging colours. The light HAL may take the LED back on the next charge or power
event.

## Usage
```sh
sh led-rainbow.sh --check           # lists every LED class device (read-only)
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh led-rainbow.sh --enable          # foreground; Ctrl+C restores the LED
nohup sh led-battery.sh --enable >/dev/null 2>&1 &   # keep running after adb exits
sh led-battery.sh --disable         # stop a running loop (it restores the LED)
sh led-color.sh --enable 255 0 255  # fixed colour
sh led-color.sh --restore
```
Only one LED loop runs at a time (pid file `state/led/loop.pid`).

## Differences from upstream
- POSIX `sh` (upstream `powerindicatorled.sh` uses `(( ))`).
- The battery loop polls every 30 s (`SRT_LED_INTERVAL`) instead of spinning
  without a sleep.
- Saves and restores each LED's brightness and active trigger.
- Uses the same rainbow sequence (step 5) and battery colour table as upstream.

## Rollback
`--restore` (or stopping a loop) writes the saved trigger, then the saved brightness,
for each LED, and deletes the backup. Backups live in `state/led/<led>.brightness`
and `state/led/<led>.trigger`. A reboot also returns the LED to the HAL's control.
