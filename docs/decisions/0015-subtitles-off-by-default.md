# 0015. YouTube subtitles are off by default, with a tray switch

- **Status:** Accepted (prototype); the "Not in the addon" part is superseded by [0017](0017-cc-switch-in-the-tv.md)
- **Date:** 2026-12-08

## Context

A player asked how to turn off the subtitles (CC) in the TV (2026-12-08). The embed address said nothing about
captions, so they followed the video's own default and the choice YouTube remembered in the app's browser profile.
The video window lets every click and key through to WoW, so YouTube's own CC button and the C key cannot be used.

## Decision

- **Off by default.** The embed address carries `cc_load_policy=0`, or `cc_load_policy=1` when subtitles are on.
- **Enforced in the page.** `cc_load_policy=0` is only a hint: videos with forced or remembered captions load the
  captions module anyway, often after playback starts. The player page therefore sends the IFrame API command
  `unloadModule('captions')` (or `loadModule` when on) with every play/pause resend, on every `onApiChange` event and
  whenever the player reports `playing`.
- **Switch.** The tray menu has a checked item **Subtitles**, saved as `Subtitles` in `settings.json`; a change applies
  to the playing video at once.
- **Not in the addon.** The addon only talks to the app through colour cells (0002, 0013); a subtitle switch does not
  justify another cell. It can move there if players ask for it in game.

## Consequences

- `loadModule`/`unloadModule` are not in YouTube's documented IFrame API; if YouTube drops them, subtitles fall back
  to `cc_load_policy` alone.
