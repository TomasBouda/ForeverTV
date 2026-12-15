# Gazzik's TV painted casing

The casing of Gazzik's TV is the narrow brass casing of 0.1.0 ([ADR 0014](../../docs/decisions/0014-narrow-brass-casing-and-settings-drawer.md)):
sculpted gold bevels, screws, gears, copper pipes, orange antenna bulbs, a green glass jewel, round TUNE knobs and a
power switch. The nameplate is blank; the addon writes "Gazzik's TV" on it. Two later paintings join it: the resize
crank painted by Codex (`crank-gazzik-raw.png`) and the settings drawer's board, bay and rat (`hatch/`, ADR 0012).

`tv-painted.png` (1254 x 1254) and `controls-painted.png` are the image-generation masters of 0.1.0; `prompts.json`
and `controls-prompts.json` keep their prompts. The masters are never modified.

The copper Gazzik casing of 2026-11-25/26 (ADR 0011) is kept for history only and nothing reads it:
`tv-gazzik-raw.png` (Codex repaint), `raw/` (the Gemini drafts, `raw/tv-gazzik-v1-gemini.jpg` the first one),
`BRIEF-gazzik.md`, `prompts-gazzik.txt`, `screenshot-gazzik.png` and `screenshot-hatch.png`.

## Rebuild

With Python 3, Pillow and NumPy, from the repository root:

```powershell
py tools/TVArt/make-art.py
```

It writes `rails.png`, `controls.png`, `antenna.png`, `badge.png`, `switches.png`, `hatch.png`, `bits.png` and
`preview.png` here and the matching `.tga` files in `addon/ForeverTV/art/` (power-of-two, uncompressed true colour,
32-bit BGRA, bottom-up, eight alpha bits, no colour map or image ID). It uses no network, game folder or screen capture.

## Slice contract

Rectangles are half-open `(left, top, right, bottom)` with a top-left origin. Lua divides by the atlas size for
`SetTexCoord`; do not invert v for the bottom-up TGA. One addon UI unit is one physical pixel.

| Texture | Canvas | Rectangle | Display / stretch contract |
| --- | --- | --- | --- |
| `rails.tga` | 256 x 128 | `(0,0,22,28)` | Fixed upper-left corner, 22 x 28. |
| | | `(22,0,196,28)` | Top edge, height 28, pixel-identical columns; stretch horizontally. |
| | | `(196,0,256,28)` | Fixed upper-right corner, 60 x 28. |
| | | `(0,32,22,54)` | Fixed lower-left corner, 22 x 22. |
| | | `(22,32,196,54)` | Bottom edge, height 22, pixel-identical columns; stretch horizontally. |
| | | `(196,32,256,54)` | Fixed lower-right corner, 60 x 22. |
| | | `(0,64,22,128)` | Left edge, width 22, pixel-identical rows; stretch vertically. |
| `controls.tga` | 64 x 256 | `(0,0,60,124)` | Fixed upper column backing, 60 x 124. |
| | | `(0,128,60,132)` | Middle column, width 60, pixel-identical rows; stretch vertically. Rows 124-128 and 132-160 repeat it, so bilinear filtering never pulls in transparent pixels. |
| | | `(0,160,60,224)` | Fixed speaker and jewel, 60 x 64. |
| `antenna.tga` | 128 x 128 | `(0,0,128,128)` | Rabbit ears, displayed 104 x 104 above the top rail. |
| `badge.tga` | 256 x 32 | `(0,0,146,24)` | Nameplate, 146 x 24, centred on the top rail. |
| `volume.tga` | 256 x 256 | cell n `(64*(n mod 4)+2, 64*floor(n/4)+2)`, 60 x 60 | The TUNE knob with a copper dial at volume step n (0-10), pointer from 7:30 to 4:30; 42 x 42 at column `(9,-46)`. |
| `keys.tga` | 256 x 128 | slot `(0,0)` 106 x 16; key i `(32*i,32)` up and `(32*i,56)` pressed, 24 x 12 | The skip keys (ADR 0018), drawn by `keys/make-svg.mjs` and built by `make-keys.ps1`, not by `make-art.py`. |
| `icon.tga` | 64 x 64 | whole | The minimap and addon list icon, from the repository's `icon.png`, also by `make-keys.ps1`. |
| `switches.tga` | 128 x 128 | `(0,0,64,64)` | Playing TUNE, 42 x 42 at column `(9,-4)`. |
| | | `(64,0,128,64)` | Paused TUNE, same place. |
| | | `(0,64,64,128)` | Power switch, 44 x 44 at column `(8,-84)`. |
| | | `(64,64,128,128)` | Resize crank: `crank-gazzik-raw.png` keyed, fitted in 56 x 56 and centred; 36 x 36 at the bottom rail's right end. |

The top and bottom rail profiles also cover the frame's title strip (height 26) and footer strip (height 22); these
are the only casing parts inside the frame. The marker rows, the state cells and the video stay clear. The minimum
frame height 195 is 124 fixed + 7 middle + 64 fixed column pixels. The 0.1.0 master measurements (outer shell
`(24,322,1232,1218)`, opening `(114,425,958,1126)`) and the crop definitions live in `make-art.py`.

## Settings drawer, board and rat

`hatch/` holds the Codex paintings (ADR 0012): `board.png`, `parts.png`, `wheel.png`, `bay.png`, `board-back.png`
and `hatch-back.png` on magenta, `rat.png` on green #00FF00. The briefs are `BRIEF-hatch.md` and `BRIEF-backs.md`,
the prompts `prompts-hatch.txt`. All six rat cells are cropped to their common box so that the frames stay aligned.

| Atlas | Region (px) | Piece | In the game |
|---|---|---|---|
| `hatch.tga` 512 x 256 | `(0,0,102,222)` | settings board, mirrored (hinges right) | front of the drawer, folds open to the right |
| | `(104,0,206,222)` | rat bay | the drawer itself, under the board |
| | `(208,0,322,160)` | inside of the old column door | unused since ADR 0014 |
| | `(324,0,426,222)` | underside of the board | right of the drawer while the board is open |
| `bits.tga` 256 x 256 | `(0,0,88,88)` | wheel | bay `(7,-37)`, rotated |
| | `(90,0,256,56)`, `(90,58,256,114)` | rat: run 1-3; run 4, idle, sleep | 56 x 56 at bay `(23,-72)` |
| | `(0,120,188,148)` | DIP up/down, pins, jumper, pad up/down, ring, latch closed/open | board; the latch on the column |

The drawer (102 x 222) slides out of the column to the right in 0.3 s; its top is 8 px above the frame's top, and it
is tucked 3 px under the column's painted edge (the column art is opaque up to x 57). Its slot clips the drawer while
it moves and is hidden when the drawer is shut.

## Verification

The build asserts power-of-two output, TGA payload sizes and pixel-identical stretch regions. `AddonSourceTests`
checks the texture references and TGA headers, Lua 5.0 syntax, the casing coverage around the frame, the marker
geometry, the controls, the volume and the drawer (it opens right of the casing, never enters the frame, shuts).

```powershell
dotnet test ForeverTV.slnx
```

`preview.png` is an offline composition of the atlases. The slide and the clipping in the real client are not
covered by tests.
