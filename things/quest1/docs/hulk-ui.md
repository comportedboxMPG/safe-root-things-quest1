# Hulk UI (Quest 1)

**Script:** [`hulk-ui.sh`](../hulk-ui.sh) · **Upstream:** [`things/hulkui.md`](../../hulkui.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `ocui_hulk_ui_enabled` |
| `--enable` writes | `true` |
| `--disable` writes | `false` |
| Restarts Oculus shell | yes |

## What it does
Turns the alternate "Hulk" colouring of the shell UI on or off.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh hulk-ui.sh --check            # read-only, no root needed
sh hulk-ui.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh hulk-ui.sh --enable
sh hulk-ui.sh --disable
sh hulk-ui.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/ocui_hulk_ui_enabled`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc ocui_hulk_ui_enabled <value from that file>`.
