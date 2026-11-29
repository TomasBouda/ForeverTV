# 0014. Back to the narrow brass casing; the settings slide out in a drawer

- **Status:** Accepted (prototype)
- **Date:** 2026-11-29
- **Supersedes:** the casing parts of [0011](0011-gazziks-tv-rebrand.md) (the copper painting, rail sizes, the
  114-wide column, repeated tiles) and the hatch mechanics of [0012](0012-service-hatch-and-rat.md) (the column front
  swinging open). The name Gazzik's TV, the serial plate, the settings board and the rat stay.

## Context

The copper Gazzik casing is wide: left 60, top 52, bottom 56 and a 114-wide column. After trying it and a golden
Codex repaint, Tomáš (2026-11-29) wants the original 0.1.0 casing back: "it was good, it has a narrow frame". He wants
to keep the volume control, the crank and the board with the rat. The old hatch swung the whole column front open,
which needs a wide column; for the narrow one he chose a slide-out panel.

## Decision

- **Casing.** The 0.1.0 brass art and slice contract return unchanged: rails top 28, bottom 22, left 22 and a
  60-wide control column, stretched uniform profiles, brass strips over the title and footer
  (`tools/TVArt/README.md`). The nameplate says "Gazzik's TV" with the serial tooltip of 0011.
- **Controls.** TUNE and power as in 0.1.0, the volume on the speaker (0013), the Codex crank in the switches atlas
  cell of the old crank. The volume bar shows on the footer bezel on a dark glass backing.
- **Drawer.** A latch on the column slides a 102 x 222 drawer out of the column to the right in 0.3 s. The drawer is
  the rat bay with the settings board on top; the board folds open to the right as in 0012 and shows the rat and his
  wheel. The latch again shuts both. The drawer lies wholly right of the casing; its slot clips it while it moves
  (`SetClipsChildren`, instant without it) and is hidden when shut.

## Alternatives

- The copper casing or the golden Codex repaint of its layout: both keep the wide frame Tomáš did not want.
- A hatch that swings the 60-wide column: the board (102 wide) does not fit behind it.

## Consequences

- Seven atlases: the five of 0.1.0 plus `hatch` and `bits`; `column.tga` is gone. The copper paintings stay in
  `tools/TVArt` for history.
- Tests check the casing coverage, that the drawer opens right of the casing, never enters the frame and shuts.
- Not verified by tests: the slide and the clipping in the real client.
