# Upstream features not ported to Quest 1

These upstream FreeXR features are deliberately **not implemented** in the Quest 1
edition. They are listed so nothing is skipped silently.

| Upstream feature | Upstream file | Why it is not ported |
|---|---|---|
| Navigator background fog | [`navigator_background_fog.md`](../../navigator_background_fog.md) | Writes `navigator_background_disabled`, which belongs to the Navigator UI. Navigator came to Quest 2/3 shells long after Quest 1 updates ended, so the final Quest 1 shell has no Navigator. |
| Rebootless UI switching | [`rebootlessuiswitching.md`](../../rebootlessuiswitching.md) | Switches between Navigator and Dock through `debug_navigator_state`. There is no Navigator on Quest 1 to switch to. |
| Dock Editor | external APK (Lumince/DockEditor) | A third-party app built for the newer Quest 2/3 Dock and needing Magisk. This project does not install incompatible system-UI packages. |
| Replace report keybind | [`reporttolibrary.md`](../../reporttolibrary.md) | Disables `com.oculus.systemux/...BugReporterActivity`, which turns off the platform's reporting UI. This port does not bypass reporting systems. The "dock library" it remaps to is also not part of the Quest 1 shell. |
| Dogfood Hub | [`dogfood_hub.md`](../../dogfood_hub.md) | Spoofs `ro.build.type=userdebug` with `magisk resetprop` and forces an internal `oculus_is_trusted_user` override. That changes platform trust and security settings, which this port does not do. |
| Home environment visual customisation | — | No verified Quest 1 command or preference was found. Not implemented rather than guessed. |
| Window placement tweaks | — | No verified Quest 1 preference was found. |
| Accessibility/developer settings | — | No Quest 1-specific setting key has been verified. Standard Android `settings` keys are not touched. |
