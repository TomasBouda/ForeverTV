# 0018. Skip keys on the TV, sent as a running total in a fifth colour cell

- **Status:** Accepted (prototype)
- **Date:** 2026-12-15
- **Extends:** [0013](0013-volume-from-the-speaker.md), [0016](0016-addon-app-protocol-check.md)

## Context

A player on CurseForge asked to click YouTube's slider in the TV, or else for a control that skips about 10 seconds
(2026-12-14). Tomáš wants 10 seconds and 1 minute, both ways (2026-12-15). The video window lets clicks through to the
game on purpose (0001), so the slider stays out of reach. A skip is an event, while the colour cells carry states.

## Decision

- **Controls.** Four keys, -1m, -10s, +10s and +1m, small brass keys in a slot inside the casing's bottom rail, and the same
  four as plain buttons in the plain frame's footer. The casing's keys show only arrows (one for 10 seconds, two for
  1 minute), because the rail is about 19 pixels high; their tooltips name the time. `/ftv skip <seconds>` and key bindings (0019) do the same.
- **Transport.** A fifth 6 x 6 cell right of the subtitles cell carries a running total of 10-second steps, modulo 64,
  as two octal digits: red and green `80 + 25 * digit`, no blue. Red never falls to the marker green's level, so it is
  never a marker hue. `MarkerDetector.ReadSkip` reads it, `SkipCounter` turns a change of the total into seconds. Presses
  between two captures add up and none is lost; up to 5 minutes may pass in one capture.
- **Start.** The total starts at 0 in every session and the cell is always shown. The first total after the TV appears
  is only the base, so a login or /reload is not a skip.
- **In the player.** The page estimates the current time from the player's last report and sends `seekTo`. Presses within
  1.5 s count from the previous target. The skip and the new time show over the video for 2 s.
- **Protocol 3.** An app from before this cell would ignore the keys silently, so the number goes up and such an app
  asks for an update. Addons with protocol 1 and 2 still work with the new app.

## Consequences

- The addon must not be released before the app version it names (0.4.0); one tag releases both (0010).
- The skips are relative only; the addon cannot show the video's time.
