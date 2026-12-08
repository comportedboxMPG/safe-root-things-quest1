# Root support (Quest 1)

Root-only actions (`--enable`, `--disable`, `--restore` on setting scripts) work with
any of these root setups. `--check`, `--dry-run`, `--help` and the read-only
utilities never need root and never call `su`.

| Root setup | How the scripts detect it | What happens |
|---|---|---|
| **QuestStack root shell** (ionstack temporary root) | `adb shell` is already uid 0 and there is no `su` binary | Scripts run directly. This root **ends at reboot**. |
| `adb root` on a debug build | same as above | same as above |
| **Magisk** | `magisk` command, or `/data/adb/magisk` | Script re-runs itself through `su -c` automatically |
| **KernelSU** | `ksud`, or `/data/adb/ksud` | same, through its `su` |
| **APatch** | `apd`, or `/data/adb/apd` | same, through its `su` |
| Other `su` | `su` in `PATH` | same |
| You already ran `su` | uid 0 with `su` present | Scripts run directly |
| Bootloader unlocked, no root (e.g. after a full QuestStack run, which factory-resets) | `ro.boot.flash.locked=0` / `verifiedbootstate=orange`, uid ≠ 0, no `su` | Stops with exit 5 and explains that QuestStack's root is temporary and that persistent root needs a su provider |

Check yours with:
```sh
sh root-status.sh              # method, provider, bootloader, SELinux
sh root-status.sh --probe-su   # also asks su for root (may prompt in the headset)
```

## Automatic su
When you are not root but a su provider exists, a root-only action runs
`su -c "sh <this script> <same options>"`. It passes along the `SRT_*` settings you
set, such as `SRT_LED_RED` and `SRT_STATE_DIR`, because some su builds reset the
environment. With Magisk you may need to accept a prompt **inside the headset** the
first time, or allow "Shell" (`com.android.shell`) in the Magisk app. If su refuses,
the script stops with exit 5 and changes nothing.

To turn this off and use `su` yourself: `SRT_NO_SU=1 sh <script> ...`.

## SELinux
Being uid 0 is not always enough. A temporary exploit root shell, such as
QuestStack's, can keep the restricted `u:r:shell:s0` SELinux context. Then
Enforcing SELinux may block writes to `/sys/class/leds`, even as root. Magisk and
KernelSU run root in an unrestricted context (`u:r:magisk:s0`, `u:r:su:s0`).

The scripts check every write. If the first LED write is refused, they put back the
saved state, stop with exit 1, and print your uid, SELinux mode and context, with an
explanation. They do **not** switch SELinux to permissive (`setenforce 0`). That is
your decision to make, and it lowers the headset's security until reboot.

## What this project does not do
It does not include, download or run ionstack or any other exploit. It does not
unlock bootloaders, patch boot images or install Magisk. Use QuestStack or Magisk
directly for those steps. Their own warnings apply: QuestStack's full run
factory-resets the headset.
