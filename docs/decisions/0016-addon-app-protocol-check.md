# 0016. The addon sends a protocol number; the app warns on a mismatch

- **Status:** Accepted (prototype)
- **Date:** 2026-12-08
- **Protocol 3:** [0018](0018-skip-keys.md)
- **Extends:** [0002](0002-play-state-in-a-marker-cell.md), [0013](0013-volume-from-the-speaker.md) (a third cell in
  the same band)

## Context

The addon (CurseForge) and the app (GitHub Releases, self-update) are installed and updated separately. Tomáš wants
both to say when their versions do not fit together (2026-12-08), before a change to the cells makes an old app or
addon misread the TV silently. The addon can only talk to the app through what it draws; the app cannot reach the
addon while the game runs.

## Decision

- **Protocol, not version.** Compatibility is a protocol number, raised only when what the addon draws for the app
  changes. Version numbers of the two parts may then differ freely.
- **Transport.** A third 6 x 6 cell right of the volume cell: pure blue `55 + 20 * protocol`, red and green zero, so
  it is never a marker hue. Always shown. `MarkerDetector.ReadProtocol` reads it from the same capture as the other
  cells.
- **Numbers.** 1 = addons without the cell (0.1.0, 0.2.0: markers, play state, volume). 2 = this addon (protocol
  cell and the subtitles cell of [0017](0017-cc-switch-in-the-tv.md) added). The app reads `Compatibility.AppProtocol` (2) and accepts addons from `MinAddonProtocol` (1).
- **App side.** On the first reading (or after about 90 ticks of TV without the cell, which means protocol 1) the app
  checks the number. Too old an addon: "update the addon, then /reload"; too new: "tray menu: Check for updates". The
  text stays over the video, inside the TV in game, until the mismatch is gone, and shows once as a notification.
  Every reading is in the log.
- **Addon side.** The addon cannot learn the app's version live, so the NO SIGNAL screen names the first app version
  that reads its protocol (`MIN_APP_VERSION`, 0.3.0). An app older than that does not read the cell and shows no warning.

## Consequences

- Raising the protocol means: bump `PROTOCOL` in the addon and `AppProtocol` in the app, and decide whether
  `MinAddonProtocol` moves too. The addon's `MIN_APP_VERSION` names the release that ships it.
