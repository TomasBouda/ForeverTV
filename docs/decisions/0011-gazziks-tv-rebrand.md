# 0011. ForeverTV becomes Gazzik's TV, a device of the Gazzik's line

- **Status:** Accepted (prototype); supersedes the art construction parts of
  [0004](0004-painted-tv-casing.md) (stretched uniform profiles, BILGEBOX plate, rail thicknesses) and the
  title/footer bezel strips of [0005](0005-controls-in-the-tv-casing.md).
- **Date:** 2026-11-25

## Context

Tomáš's addons are being gathered into one family, the Gazzik's line: devices made by the goblin Gazzik, with one
painted look (reddish copper, worn brass, domed rivets, solder seams, CRT green) and a maker plate
"GAZZIK INDUSTRIES UNLIMITED · TELECOM" (the line's style guide lives in the private WoWAddons repository,
`design/gazziks/style.md`). ForeverTV is the line's TV. The plan (option A) changes what players see and keeps
every technical name, so nothing breaks for existing installs, saved settings, the CurseForge project or the release
pipeline.

## Decision

**Name.** Players see **Gazzik's TV**: the addon title in the TOC, the title bar and the model plate of the casing,
the tray icon, its notifications and menu, the app windows, and the browser extension name. These stay
**ForeverTV**: the addon folder and TOC file, `ForeverTVDB`, `/ftv`, the app executable, its data folder and
single-instance name, `/health` `name`, the GitHub repository, the version tag prefix and CurseForge project
1805915. Renaming the CurseForge project page is left to Tomáš.

**Casing.** A new painting replaces BILGEBOX. Gemini (Antigravity `image-generator`) painted it on flat magenta,
because Codex `image_gen` answered 403 Forbidden on 2026-11-25; Tomáš chose variant C (riveted ring) from three.
The prompts are in `tools/TVArt/prompts-gazzik.txt`, the approved painting is `tools/TVArt/raw/tv-gazzik-v1-gemini.jpg` (replaced by the repaint of 0012).
`tools/TVArt/make-art.py` keys out the magenta, removes the purple spill, cuts the pieces and scales them by 0.4;
it draws no detail.

- The whole casing lies **outside** the frame: left 60, top 52, bottom 56, right 40 + a 114-wide control column.
  The title and footer strips are plain dark screen glass (no bezel strips), so the marker bands, the state cell
  and the video keep their geometry and colours exactly as before.
- Corners are fixed. The straight runs **repeat** a painted tile with one outer and one bezel rivet and cut the
  last tile short, laid out from `OnSizeChanged`; the tiles are cross-faded at their ends so repeats meet without a
  seam. Stretching (0004) would smear the rivets of this painting.
- The column carries the painted bulb, TUNE knob, power lever and speaker. The knob's paused state is the same
  painted knob turned a quarter clockwise by the build, inside a circular mask, so the riveted ring stays put. The
  power button lies over the painted lever and has no texture of its own. The resize crank is a separate painted
  sprite at the column's bottom-right corner (`crank-gazzik-raw.png`, painted by Codex on 2026-11-26). Tooltips and behaviour of TUNE, power and crank are unchanged (0005).
- The model plate shows "Gazzik's TV". A device carries no other text, so the maker text and a serial number go
  into the plate's tooltip, with the line's running joke: the TV is free and Gazzik hates that.
- With the TV on and no picture yet, the screen shows "NO SIGNAL" in dim phosphor green (55 % alpha), far from
  the pure marker green the app looks for.

**GazzikKit.** The shared Gazzik's line library is not embedded. It lives in the private WoWAddons repository and
ForeverTV is public; the TV needs only the serial number. ForeverTV makes its own once per account in
`ForeverTVDB.serial` in the GazzikKit format (`GZK-TV-XXXX-XXX7`, one in eight `-REFURB`).

## Alternatives considered

- Rename everything (folder, saved variables, slash command, project): breaks existing installs and settings for a
  name players never type.
- Keep the old bezel strips in the title/footer interiors: they come from the old art and would need a matching
  cut from the new painting; the dark strips read as the screen's edge and keep the frame untouched.
- Stretch a plain profile instead of tiling: simpler, but this painting has rivets every few centimetres.
- Embed GazzikKit: a second copy of a private library in a public addon for one serial number.

## Consequences

- Version 0.2.0. The art atlases are now `rails` (512 x 256), `column` (128 x 256) and `switches` (128 x 128); the
  slice contract is in [the art README](../../tools/TVArt/README.md). `antenna`, `badge` and `controls` are gone.
- Tests check the atlas formats, that the casing never enters the frame or the marker bands at minimum, default
  and large sizes, that the runs leave no gap, and the serial on the model plate. The test host fires
  `OnSizeChanged` from `SetSize`.
- The extension's store listing name changes with the manifest; the Chrome Web Store text has to follow.
- Not verified by tests: how the casing looks in the real client at other UI scales; the AddonStudio screenshot and
  a check in game cover that.

**Update 2026-11-26:** Codex `image_gen` works again. It painted the crank and repainted the casing to match it;
the repaint and the service hatch are recorded in [0012](0012-service-hatch-and-rat.md).

**Update 2026-11-29:** the casing parts are superseded by [0014](0014-narrow-brass-casing-and-settings-drawer.md): the narrow
0.1.0 brass casing is back. The name, the serial plate and NO SIGNAL stay.
