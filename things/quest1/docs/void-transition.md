# Void transition (Quest 1)

**Script:** [`void-transition.sh`](../void-transition.sh) · **Upstream:** [`things/voidtransition.md`](../../voidtransition.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `shell_immersive_transitions_enabled` |
| `--enable` writes | `false` |
| `--disable` writes | `true` |
| Restarts Oculus shell | yes |

## What it does
`--enable` switches to the plain void transition between apps (immersive transitions off). `--disable` turns immersive transitions back on. Upstream notes this setting does not persist across reboots on Quest 2/3.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh void-transition.sh --check            # read-only, no root needed
sh void-transition.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh void-transition.sh --enable
sh void-transition.sh --disable
sh void-transition.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/shell_immersive_transitions_enabled`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc shell_immersive_transitions_enabled <value from that file>`.
