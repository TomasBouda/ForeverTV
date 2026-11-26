# Gazzik's TV painted casing

The casing of Gazzik's TV, a Gazzik Industries Telecom device ([ADR 0011](../../docs/decisions/0011-gazziks-tv-rebrand.md)).
Reddish copper plates, worn brass corner caps and bezels, domed rivets, a solder seam, a strip of cloth tape, an
amber bulb, a riveted TUNE knob, a toggle lever, a round speaker and a rabbit-ear antenna on a copper dome.
The model plate is blank; the addon writes "Gazzik's TV" on it.

`tv-gazzik-raw.png` is the approved painting (1376 x 768): Codex `image_gen` repainted it on 2026-11-26 in the style
of the resize crank, with the layout of the first painting ([ADR 0012](../../docs/decisions/0012-service-hatch-and-rat.md));
the full-size output is `raw/tv-gazzik-v2-codex-1679.png`. The first painting (variant C, Gemini on flat magenta,
prompts in `prompts-gazzik.txt`, brief in `BRIEF-gazzik.md`) is `raw/tv-gazzik-v1-gemini.jpg`.
`crank-gazzik-raw.png` is the resize crank painted by Codex. `raw/` keeps the other drafts.
The masters are never modified. The old BILGEBOX masters (`tv-painted.png`, `controls-painted.png`, their prompts
and `preview.png`) stay for history; nothing reads them any more.

## Rebuild

With Python 3, Pillow and NumPy, from the repository root:

```powershell
py tools/TVArt/make-art.py
```

It writes `rails-gazzik.png`, `column-gazzik.png`, `switches-gazzik.png` and `preview-gazzik.png` here and the
matching `.tga` files in `addon/ForeverTV/art/` (power-of-two, uncompressed true colour, 32-bit BGRA, bottom-up,
eight alpha bits, no colour map or image ID). It uses no network, game folder or screen capture.

Processing: alpha from the distance to magenta, `clip((d - 70) / 90)`; the magenta is unmixed from soft edges and the
blue cast (blue above green) removed from edges and reduced on the body; every piece is cut from the painting,
resized by **0.4** with premultiplied alpha, and packed. Repeated tiles are cross-faded over their last 20 source
pixels so that repeats meet without a seam. The paused TUNE knob is the painted knob turned 90° clockwise inside a
circular mask (radius 54 source px round (1147.5, 320)); outside the mask the column's own ring shows. No detail is
drawn by code.

## Slice contract

Rectangles are half-open `(left, top, right, bottom)` with a top-left origin. Lua divides by the atlas size for
`SetTexCoord`. One addon UI unit is one physical pixel (the frame's inherited scale).

The painting's opening `(250,245,905,595)` is the addon frame; every piece lies outside it. Around the frame the
casing is **left 60, top 52, bottom 56, right 40** plus the **114-wide control column**, which runs from 52 above
the frame to 56 below it.

| Atlas | Rectangle | Piece | Source in the painting | Placement |
| --- | --- | --- | --- | --- |
| `rails.tga` 512 x 256 | `(298,0,374,52)` | top-left corner | `(100,115,290,245)` | top band, from frame left -60 |
| | `(374,0,446,52)` | top tile, repeated | `(680,115,860,245)` | from +76 of the band to 66 before its end |
| | `(446,0,512,52)` | top-right | `(840,115,1005,245)` | top band end (frame right +40) |
| | `(0,0,152,56)` | bottom-left with tape | `(100,595,480,735)` | bottom band, from frame left -60 |
| | `(152,0,232,56)` | bottom tile, repeated | `(480,595,680,735)` | from +152 to 66 before the end |
| | `(232,0,298,56)` | bottom-right | `(840,595,1005,735)` | bottom band end |
| | `(0,64,60,136)` | left top with seam | `(100,245,250,425)` | left of the frame, top |
| | `(60,64,120,106)` | left tile, repeated | `(100,290,250,395)` | from 72 below the top to 44 above the bottom |
| | `(120,64,180,108)` | left bottom with tape | `(100,485,250,595)` | left of the frame, bottom |
| | `(180,64,220,142)` | right top | `(905,245,1005,440)` | right of the frame, top |
| | `(220,64,260,104)` | right tile, repeated | `(905,300,1005,400)` | from 78 to 22 above the bottom |
| | `(260,64,300,86)` | right bottom | `(905,540,1005,595)` | right of the frame, bottom |
| | `(300,64,382,88)` | model plate | `(475,140,680,200)` | shown at 100 x 29, centred 30 above the frame's top centre |
| | `(0,160,260,206)` | antenna and dome | `(345,15,995,130)`, rail rows below y 120 cleared | bottom-left at frame top centre (-93, +46) |
| `column.tga` 128 x 256 | `(0,0,114,156)` | bulb, knob ring, lever | `(1005,115,1290,505)` | column top |
| | `(0,248,114,252)` | plain copper, repeated | `(1005,505,1290,515)` | from 156 to 88 above the column's bottom |
| | `(0,160,114,248)` | speaker | `(1005,515,1290,735)` | column bottom |
| `switches.tga` 128 x 128 | `(0,0,64,64)` | TUNE, playing | knob cell 160 round (1147.5, 312) | button 64 x 64 at column `(25,-47)` |
| | `(64,0,128,64)` | TUNE, paused | the same, turned 90° | same button |
| | `(64,64,128,128)` | resize crank | `crank-gazzik-raw.png`, keyed, fitted in 56 x 56 | button 48 x 48, column bottom-right `(6,-6)` |

The power button (48 x 42 at column `(34,-112)`) lies over the painted lever and has no texture.

At the minimum frame (252 x 195) the runs still have room: top 210, bottom 134, left 79, right 95, column 59 pixels.
The last tile of each run is cut short through its texture coordinates; tiles are reused while resizing.

## Service hatch and rat

`hatch/` holds the Codex paintings for the service hatch (ADR 0012): `board.png`, `parts.png` and `wheel.png` on
magenta, `bay.png`, `hatch-back.png` and `board-back.png` on magenta, `rat.png` on green #00FF00 (his tail and ears are pink). The brief is `BRIEF-hatch.md`,
the prompts `prompts-hatch.txt`. `make-art.py` builds them only when `hatch/parts.png` exists; all six rat cells are
cropped to their common box so that the frames stay aligned.

| Atlas | Region (px) | Piece | Source | In the game |
|---|---|---|---|---|
| `hatch.tga` 512 x 256 | `(0,0,102,222)` | settings board | `board.png`, mirrored (hinges right), stretched | column `(6,-10)` |
| | `(104,0,206,222)` | rat bay | `bay.png`, stretched | behind the board |
| | `(208,0,322,74)`, `(208,76,322,150)` | inside of the column door: top, bottom | `hatch-back.png`, 114 wide | right of the column |
| | `(208,156,322,160)` | inside of the column door: plain band | 40 % down, between the hinges; rows 152-168 repeat it | between top and bottom |
| | `(324,0,426,222)` | underside of the board | `board-back.png`, stretched | right of the board, on the open door |
| `bits.tga` 256 x 256 | `(0,0,88,88)` | wheel | `wheel.png` | bay `(7,-37)`, rotated |
| | `(90,0,256,56)`, `(90,58,256,114)` | rat: run 1-3; run 4, idle, sleep | `rat.png`, 3 x 2 cells | 56 x 56 at bay `(23,-72)` |
| | `(0,120,188,148)` | DIP up/down, pins, jumper, pad up/down, ring, latch closed/open | `parts.png` rows 1-3 | board and column rim |
