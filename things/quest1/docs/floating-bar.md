# Floating bar under apps (Quest 1)

**Script:** [`floating-bar.sh`](../floating-bar.sh) · **Upstream:** [`things/floatingbar.md`](../../floatingbar.md)
**Status:** Untested on hardware · **Needs:** existing root ([any supported method](root-support.md)), `pm`, `dumpsys`

Upstream disables one of two `com.oculus.vrshell` components:
`com.oculus.panelapp.controlbar.ControlBarActivity` (shell v77 and later) or
`com.oculus.panelapp.controlbar.ControlBarPanelService` (older). Quest 1 firmware
is far older than v77. The script acts only on a component that
`dumpsys package com.oculus.vrshell` actually lists. If neither is listed, it
reports the feature as unavailable (exit 6) and changes nothing.

```sh
sh floating-bar.sh --check
# root: QuestStack root shell, or Magisk/KernelSU/APatch (su is called for you)
sh floating-bar.sh --disable   # hide the bar  (pm disable-user --user 0 ...)
sh floating-bar.sh --enable    # show the bar  (pm enable --user 0 ...)
sh floating-bar.sh --restore
```

## Rollback
Before the first change, the script saves the component's state from `dumpsys`:
`default`, `enabled` or `disabled`. `--restore` puts back exactly that state.
For `default` it uses `pm default-state`, not `pm enable`.
