# No controller requirement (Quest 1)

**Script:** [`no-controller-join.sh`](../no-controller-join.sh) · **Upstream:** [`things/nocontrollerjoin.md`](../../nocontrollerjoin.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `oculuspreferences`

| | |
|---|---|
| Preference key | `vrshell_skip_launchcheck_requires_controllers_enabled` |
| `--enable` writes | `true` |
| `--disable` writes | `false` |
| Restarts Oculus shell | no |

## What it does
Skips the shell check that blocks launching controller-only apps when no controllers are connected, for example when using hand tracking.

## Quest 1 notes
This key comes from the upstream Quest 2/3 guide. Nobody has confirmed it exists in
the final Quest 1 shell. The script reads the current value with
`oculuspreferences --getc` first. If the key or `--getc` is missing, it stops
without changing anything (exit 6), because `--restore` would have no real value
to put back. If the value reads back unchanged after writing, the script warns that
the shell probably ignores the key.

## Usage
```sh
sh no-controller-join.sh --check            # read-only, no root needed
sh no-controller-join.sh --dry-run          # preview --enable
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh no-controller-join.sh --enable
sh no-controller-join.sh --disable
sh no-controller-join.sh --restore          # writes back the saved original value
```

## Rollback
`--restore` writes the value saved before the first change, from
`/data/local/tmp/srt-quest1/state/pref/vrshell_skip_launchcheck_requires_controllers_enabled`, then deletes the backup. If the write
fails, the backup is kept so you can try again. Manual fallback:
`oculuspreferences --setc vrshell_skip_launchcheck_requires_controllers_enabled <value from that file>`.
