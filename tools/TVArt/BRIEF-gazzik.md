# Brief: Gazzik's TV casing (Codex image_gen)

## Goal
ForeverTV becomes a Gazzik's device: **Gazzik's TV**, division `TELECOM` (Tomáš, 2026-11-25). Its optional TV casing
(the "BILGEBOX" brass frame, `tv-painted.png` + `controls-painted.png` in this folder) gets a new look that belongs to
the Gazzik's family. These are drafts for Tomáš to approve; nothing goes into the addon yet.

Read first:
- `F:\Root\GIT\WoWAddons\design\gazziks\style.md`. Use its **STYLE block and NEGATIVE block word for word** in every
  prompt. Replace `{DIVISION}` with `TELECOM` and `{DEVICE SHAPE}` with the shape below.
- `F:\Root\GIT\Agents\WoW\design\forever-gps\case-v2-1024.png`: the reference device (GPS 3000). Copy its materials
  exactly: reddish copper plates, worn brass corner caps and bezels, big domed brass rivets, silver solder-bead seams,
  thick dark outlines, warm upper-left light. Look at it yourself, but **do not pass any reference image to
  image_gen** (reference uploads fail with 403 Forbidden); describe the look in the prompt text instead.
- `tv-painted.png` and `preview.png` in this folder: the OLD casing. Keep its layout (it is sliced by code), change
  only the look. The old one is plain gold; the new one must read as the GPS's sibling.

Device shape for the style block: "a wide landscape goblin television set: a heavy riveted copper-and-brass frame
round a big empty screen opening, a control column on the right with a ridged tuning knob, a toggle lever and a round
speaker, crooked rabbit-ear antenna on top".

There is **no screen glass** in the casing: the video is drawn inside the opening by another program. The opening
is fully transparent (alpha 0). The maker plate is blank in all paintings (the addon writes its text).

## 1. Casing master `tv-gazzik.png`
1024 x 1024 RGBA, real transparent background (transparent_background=true), orthographic straight front view, no
shadow, no backdrop.
- **Casing:** outer rectangle x 32..992, y 224..928.
- **Opening:** an exact, empty, transparent, axis-aligned rectangle x 80..840, y 272..880, square corners. Nothing
  (no bezel lip, no glass, no glow) reaches into it.
- **Top rail** (y 224..272) and **bottom rail** (y 880..928), 48 px thick; **left rail** x 32..80, 48 px thick:
  copper bands with a brass bevel on both edges. The middle parts of these rails get stretched by code, so they must be
  **plain and uniform along their length**: no rivets, seams, dents or tape in x 200..700 of the top/bottom rail and
  y 400..780 of the left rail. Put the detail in the four corners instead: chunky battered brass corner caps with 2-3
  domed rivets each, like the GPS corners.
- **Top rail centre:** a blank riveted brass model plate (no text), about x 400..620, y 228..268.
- **Right control column** x 840..992 (152 wide), copper plate with brass edging:
  - y 272..620: plain copper with a few rivets near its top and bottom only (the knob and lever are separate sprites
    laid on it by code); it must be uniform in y 560..620;
  - y 620..700: plain uniform copper (stretched by code);
  - y 720..880: a ROUND brass speaker grille (perforated, like the GPS speaker), centred near (916, 800), about 120 px
    across, and one small amber warning bulb (unlit, dull amber glass) above it near (916, 728).
- **Antenna:** a SEPARATE sprite above the casing, not touching it, inside x 70..330, y 20..208: two crooked brass
  rabbit ears on a riveted copper base, a small red glass bulb on the tip of each ear (like the GPS antenna), one ear
  bent.
- Rest of the canvas alpha 0.

## 2. Controls `controls-gazzik.png`
1024 x 1024 RGBA, transparent, same style and light, four separate sprites in a 2 x 2 grid of 512 cells, each centred
in its cell and filling about 80 % of it:
- top-left: the TUNE knob, a big ridged brass rotary knob on a copper ring with rivets, pointer notch at 10 o'clock;
- top-right: the SAME knob, identical in every way, pointer notch at 2 o'clock;
- bottom-left: a power toggle lever on a small riveted brass plate, the lever up, with a red ball tip (portrait,
  about 0.6 wide : 1 tall);
- bottom-right: a brass resize crank handle with a wooden or copper grip, seen from the front, pointing to the lower
  right.
No text, no marks, no labels.

## 3. Plates `plates-gazzik.png`
1024 x 1024 RGBA, transparent, same style, separate sprites:
- a blank riveted brass **model plate**, wide 6 : 1, inside x 64..960, y 40..190 (it will hold the model name);
- a blank riveted brass **maker plate**, long and thin 11 : 1, inside x 32..992, y 260..350 (it will hold
  "GAZZIK INDUSTRIES UNLIMITED · TELECOM");
- one strip of **beige cloth tape**, slightly crooked, about 5 : 1, inside x 64..640, y 440..560;
- a vertical **silver solder-bead seam** (a welded crack on copper, like the GPS's), only the beads and the crack
  line on transparent, inside x 800..900, y 440..960.

## Rules
- `addon/ForeverTV/ForeverTV.lua` and other files outside this folder may change while you work: another agent
  (the one that wrote this brief) is editing them on purpose. Ignore them and carry on.
- Use the built-in image_gen tool with transparent_background=true. At most 3 tries per image; keep the best.
- Append every exact prompt to `prompts-gazzik.txt` in this folder under a heading per file.
- Verify each output: 1024 x 1024 RGBA, alpha 0 in the corners and in the opening, alpha 255 on the body. For the
  casing, measure the real outer bounds, the real opening bounds (first and last opaque column/row round it), the
  model plate bounds, the speaker centre and the antenna bounds; write them to `measurements-gazzik.json`.
  image_gen rarely hits exact pixels: report the measured values, do not force them and do not draw detail with code.
  You may only make alpha <= 10 fully transparent and alpha >= 250 fully opaque.
- Make `preview-gazzik.png`: the old `tv-painted.png`, the new `tv-gazzik.png` and the GPS `case-v2-1024.png` side by
  side on mid-grey at the same height, and below them the controls and plates.
- Do not touch any other file and do not commit. Report in Czech in a short note (what you made, measurements, what
  is off).

## Gemini variant (2026-11-25, Codex image_gen returns 403)
If you are Gemini / Antigravity: use the `image-generator` subagent. It writes opaque images, so:
- instead of a transparent background, paint every image on a **flat, solid, pure magenta #FF00FF background**
  (no gradient, no shadow, no vignette); the empty screen opening of the casing is also flat #FF00FF. Avoid magenta,
  pink or purple anywhere on the device itself. The other agent keys the magenta out afterwards.
- save the results as `tv-gazzik-raw.(png|jpg)`, `controls-gazzik-raw.(png|jpg)`, `plates-gazzik-raw.(png|jpg)`;
  square, as large as the generator allows (1024 or more).
- skip the alpha checks, measurements and preview (the other agent does them); just append the exact prompts to
  `prompts-gazzik.txt` and report in Czech which files you made and their pixel sizes.
