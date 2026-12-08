# Rainbow draw_frame (Quest 1)

**Script:** [`drawframe-rainbow.sh`](../drawframe-rainbow.sh) · **Upstream:** [`things/drawframe.md`](../../drawframe.md)
**Status:** Untested on hardware · **Needs:** the `draw_frame` tool (checked first); no root in upstream

Cycles the display through red, green and blue for one second each using
`draw_frame -r|-g|-b 255`. Nothing persists. Ctrl+C kills the running
`draw_frame`, so you do not need upstream's second Ctrl+C. **This is a full-screen
flashing effect.** Options: `--check`, `--enable`, `--dry-run`, `--help`. There is
no `--restore`, because nothing is saved or changed.
