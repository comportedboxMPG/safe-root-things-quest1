# Infinite floating panels (Quest 1)

**Script:** [`infinite-panels.sh`](../infinite-panels.sh) · **Upstream:** [`things/infinitefloatingpanels.md`](../../infinitefloatingpanels.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `debug_infinite_spatial_panels_enabled` |
| `--enable` writes | `true` |
| `--disable` writes | `false` |
| Restarts Oculus shell | yes |

## What it does
Removes the limit on how many floating (spatial) panels can be open. This is a debug flag: more open panels cost more memory on the Snapdragon 835.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh infinite-panels.sh --check            # read-only, no root needed
sh infinite-panels.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh infinite-panels.sh --enable
sh infinite-panels.sh --disable
sh infinite-panels.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/debug_infinite_spatial_panels_enabled`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc debug_infinite_spatial_panels_enabled <value from that file>`.
