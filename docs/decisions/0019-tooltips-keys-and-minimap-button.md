# 0019. Own tooltip placement, key bindings and a minimap button

- **Status:** Accepted (prototype)
- **Date:** 2026-12-15

## Context

A player reported that hovering the volume knob stops the video when the TV stands near the right edge of the screen
(CurseForge, 2026-12-14). The game keeps a tooltip on the screen by pushing it back, there over the TV's top right
marker; the app loses the TV, hides the video and pauses it. The same player asked for a minimap button or a key
instead of only `/ftv`.

## Decision

- **Tooltips.** The addon places its own tooltips (`PlaceTip`): beside the control where that is on the screen and clear
  of the frame, else beside the whole frame. When no side has room there is no tooltip. Moving or resizing the TV hides
  it.
- **Keys.** `Bindings.xml` offers the TV on/off, play/pause and the four skips of 0018. None is bound by default.
- **Minimap button.** A plain button without a library, shown by default: left click turns the TV on or off, right click
  plays or pauses, dragging moves it. `/ftv minimap` or the plain frame's settings hide it
  (`ForeverTVDB.noMinimap`, `ForeverTVDB.minimapAngle`).

## Consequences

- Tooltips and windows of the game or other addons can still cover a marker and hide the video. Holding the picture
  with fewer than four markers would fix that, but the video would then also lie over the game's own windows.
