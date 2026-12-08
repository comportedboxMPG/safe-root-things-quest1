# Teleport anywhere in home (Quest 1)

**Script:** [`teleport-anywhere.sh`](../teleport-anywhere.sh) · **Upstream:** [`things/disable_teleport_limit_in_home_environment.md`](../../disable_teleport_limit_in_home_environment.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `shell_teleport_anywhere` |
| `--enable` writes | `true` |
| `--disable` writes | `false` |
| Restarts Oculus shell | no |

## What it does
Removes the limits on where you can teleport in the home environment. Guardian is not changed.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh teleport-anywhere.sh --check            # read-only, no root needed
sh teleport-anywhere.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh teleport-anywhere.sh --enable
sh teleport-anywhere.sh --disable
sh teleport-anywhere.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/shell_teleport_anywhere`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc shell_teleport_anywhere <value from that file>`.
