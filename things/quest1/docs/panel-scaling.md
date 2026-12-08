# Panel scaling (Quest 1)

**Script:** [`panel-scaling.sh`](../panel-scaling.sh) · **Upstream:** [`things/fixed_panels.md`](../../fixed_panels.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `panel_scaling` |
| `--enable` writes | `true` |
| `--disable` writes | `false` |
| Restarts Oculus shell | yes |

## What it does
Turns the resize option for shell panels on or off.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh panel-scaling.sh --check            # read-only, no root needed
sh panel-scaling.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh panel-scaling.sh --enable
sh panel-scaling.sh --disable
sh panel-scaling.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/panel_scaling`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc panel_scaling <value from that file>`.
