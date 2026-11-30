# 0013. The speaker sets the volume, sent in a second colour cell

- **Status:** Accepted (prototype)
- **Date:** 2026-11-29
- **Extends:** [0002](0002-play-state-in-a-marker-cell.md) (one more cell after the play state cell)

## Context

Tomáš wants a control for the volume on the TV (2026-11-29). The video plays in the app's YouTube embed, so the volume
has to travel from the addon to the app like the play state does. 0002 left room for "one more cell" before
PixelBridge is worth it.

## Decision

- **Control.** A copper volume knob under TUNE on the control column is a button: left click or wheel up is one step
  louder, right click or wheel down one step quieter. There are 10 steps, 0 is silent. `/ftv vol 0-10`, `/ftv vol +`
  and `/ftv vol -` do the same. The plain frame has a `Vol n` button left of Play with the same clicks and wheel
  (Tomáš, 2026-11-30). The step is saved in `ForeverTVDB.volume`. The knob's painted pointer turns from 7:30
  (0) to 4:30 (10): `volume.tga` holds the 11 positions, so no texture rotation is needed. (First the speaker grille
  itself was the button; Tomáš, 2026-11-30: "the volume must have a nice button", "put it up with the others".)
- **Feedback.** The app shows a phosphor bar `VOL` with ten segments over the video for 2 s after a change, like an
  old set's on-screen display; the first reading after the app starts only applies the volume. The speaker's tooltip
  says `Volume n / 10`. (First drawn by the addon on the casing; Tomáš, 2026-11-30: "put it into the video". The app
  window is not in the screen capture, so the bar never disturbs the markers.)
- **Transport.** A second 6 x 6 cell right of the play state cell, in the same top band: pure red `55 + 20 * step`,
  green and blue zero. Green and blue stay low, so it is never one of the marker hues and cannot form a marker. The
  app reads it from the same capture as the play state (`MarkerDetector.ReadVolume`, tolerance 10 per channel) and
  calls the player's `setVolume(step * 10)`; the page sends it again with every play or pause, so a new video keeps it.
- **No saved volume, no cell.** Until the player touches the speaker the cell stays hidden and the app leaves YouTube's
  own volume alone, so an older addon or a fresh install changes nothing.
- The tray app's Mute stays separate; muted stays muted at any step.

## Consequences

- The top band now carries two state cells after the top-left marker; a third would still fit before PixelBridge.
- Exact red values depend on the client drawing a colour texture without filtering, as the marker colours already do.
  The app and the addon have unit tests (MoonSharp host, fake screen); the volume in the real client with the app
  running is not verified yet.
