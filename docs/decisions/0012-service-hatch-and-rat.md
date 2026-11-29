# 0012. The service hatch: a settings board and a rat in a wheel

- **Status:** Accepted (prototype)
- **Date:** 2026-11-26

## Context

Gazzik's devices open up. Gazzik's GPS (private WoWAddons repository, its ADR 0212 points 17 and 24) drops its front
lid onto a settings board, and behind the board a hamster runs in a wheel. Tomáš (2026-11-26) wants the same for the
TV: "a flip-open TV with the settings, and after another flip again a rodent, this time differently coloured", then
"this time we will put a rat there". On the same day he asked for the casing to be repainted to match the resize
crank that Codex painted.

The TV cannot drop its front like the GPS: the desktop app lays its video window over the frame and finds the frame
by its corner markers, so anything that covers the screen would either hide under the video or hide the markers.

## Decision

- **The hatch is the control column.** A latch on the column's left rim swings the whole column front (bulb, TUNE
  knob, lever, speaker, crank) open on its right hinges: in 0.3 s it narrows towards the hinges, then its inside
  unfolds to the right at the door's full width (114 px; a narrow, foreshortened back looked wrong in the game). The latch again, or a click on the open back, shuts it. The video, the markers and the
  state cell are never covered.
- **The settings board** (102 x 222 px) sits at the top of the opened column:
  - four DIP switches with silkscreen labels: LOCK (no moving or resizing, `ForeverTVDB.locked`), ANT (the antenna,
    `noAntenna`), TIPS (the casing's tooltips, `noTips`) and CASE (down takes the casing off; `/ftv tv` puts it back);
  - a SIZE jumper on three pin pairs for a 480 x 270, 640 x 360 or 960 x 540 picture; the cap sits on the pair that
    matches the current size and is missing for any other size;
  - a RESET pad that moves the TV back to the middle of the screen.
  - LOCK also blocks the jumper and the pad. A slash command or the game's Options page is not added: the board is the
    settings.
- **The rat.** A pull ring on the board's left edge swings the board open on its right hinges; its underside,
  full width, comes to lie on the open column door. Hinged on the left, a full-width board would cover the frame. Behind it a charcoal-grey sewer rat with a white
  chest blaze and brass goggles runs in a brass wheel whose axle drives a little dynamo: he runs while the TV plays,
  sits and cleans his whiskers while it is paused, and sleeps while the player is AFK. A click makes him sprint for
  3 s. The TV reads no player speed (unlike the GPS hamster), so no secret values are involved.
- Neither door is saved; the casing going away shuts both at once.
- **Art.** Codex `image_gen` (working again on 2026-11-26 after the 403 of 0011) repainted the casing in the crank's
  style with the same layout and aspect; it is scaled to 1376 x 768 and keeps the slice contract of 0011 (only the
  knob centre moved to (1147.5, 312)). The Gemini painting of 0011 stays in `tools/TVArt/raw/`. Codex also painted the
  hatch parts and the rat (`tools/TVArt/hatch/`, prompts in `prompts-hatch.txt`); `make-art.py` cuts them into
  `hatch.tga` (512 x 256) and `bits.tga` (256 x 256). The rat is painted on green, not magenta, because of his pink
  tail and ears.

## Alternatives considered

- Drop the whole front like the GPS: covers the video and the markers.
- A hamster again: Tomáš chose a rat.
- Drive the wheel from the player's speed like the GPS: needs `GetUnitSpeed`, which can be a secret value in 16001;
  the TV's own play state fits a TV better.

## Consequences

- Two more atlases; tests check them, that the opened hatch never enters the frame, the switches, the jumper, the
  ring and the rat's poses.
- Not verified by tests: the swing and the wheel's rotation in the real client.

**Update 2026-11-29:** the hatch mechanics are superseded by [0014](0014-narrow-brass-casing-and-settings-drawer.md): the
board and the rat now sit in a drawer that slides out of the narrow column. The board, its switches and the rat stay.
