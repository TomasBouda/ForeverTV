# 0017. A CC switch in the TV, sent in a fourth colour cell

- **Status:** Accepted (prototype)
- **Date:** 2026-12-08
- **Supersedes:** the "Not in the addon" part of [0015](0015-subtitles-off-by-default.md)
- **Extends:** [0013](0013-volume-from-the-speaker.md), [0016](0016-addon-app-protocol-check.md)

## Context

0015 put the subtitle switch only in the tray menu. Tomáš wants to turn subtitles off from the TV in game too
(2026-12-08).

## Decision

- **Controls.** A CC DIP switch on the settings board, right of the SIZE jumper, its label in the row of S, M and L;
  a "Subtitles: on/off" row in the plain frame's settings; `/ftv cc` toggles, `/ftv cc on` and `/ftv cc off` set it.
  Saved in `ForeverTVDB.cc`.
- **Transport.** A fourth 6 x 6 cell right of the protocol cell: yellow (255, 255, 0) on, olive (128, 128, 0) off.
  Red and green equal and high, so it is never a marker hue. `MarkerDetector.ReadSubtitles` reads it.
- **Who wins.** As with the volume, the cell stays hidden until the player uses the switch, and the app applies the
  cell only when its value changes. So the tray **Subtitles** item still works until CC in the TV is flipped again,
  and the tray item follows the TV's switch.
- **Protocol.** The cell is part of protocol 2 (0016), which had not been released yet, so the number stays 2.
