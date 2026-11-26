# Brief: Gazzik's TV, the service hatch and the rat

Paint game UI sprites with your image generation tool (image_gen). Never draw anything with code. If image generation
fails, say so with the exact error and stop. Up to 2 tries per image; keep the best. Do not commit.

## Context
`tv-reference.png` in this folder is the approved casing of Gazzik's TV (a goblin television). The vertical control
column on its right (amber bulb, TUNE knob, red-tipped lever, speaker) is a **hatch**: it swings open on its right
edge. Behind it is a goblin circuit board with settings switches. The board is a door too: a pull ring swings it
open, and behind it, in a cramped bay, **a rat** runs in a brass wheel whose axle drives the TV's dynamo.
`style-reference.png` (the approved resize crank) and `tv-reference.png` set the style for everything.

## Style (every image)
Rich painterly hand-painted game-icon look: saturated warm golden brass with bright highlights, reddish-orange copper
with scratches and dents, a little verdigris in the seams, silver solder beads, big glossy domed brass rivets, thick
dark outlines, warm golden light from the upper left, strong value contrast, orthographic straight front view.
Original design. No text, letters or numbers anywhere. No logos, no Blizzard or Warcraft art, no people, goblins or
hands. Not cute, not cartoony, not photo-real.

## Images (save each in this folder under exactly this name)

1. `board.png`, portrait 1024 x 1536, background flat pure magenta #FF00FF.
   The settings circuit board seen from the front, filling a centred tall rectangle of aspect 0.46 (about
   700 x 1520 px): an olive-green goblin PCB in a riveted brass frame, copper traces, a few capacitors and resistors,
   one scorch mark, one strip of beige cloth tape. Leave these zones **plain** (flat board, only traces around them),
   because the game puts sprites there:
   - a horizontal row zone across the board's upper third, about 70 % of the board width and 12 % of its height
     (for four DIP switches),
   - a zone in the middle, about 60 % wide and 8 % high (for a pin header),
   - a round brass solder pad area near the bottom, about 25 % of the width, centred.
   Two small brass hinge knuckles on the board's LEFT edge. No magenta, pink or purple on the board.
2. `bay.png`, portrait 1024 x 1536, **opaque**, filling the canvas edge to edge.
   The cramped cavity behind the board, seen straight from the front: a riveted box of dark scratched brass and
   copper, walls receding a little, darker back wall, warm light from the upper left. In the upper half, a round dark
   recess for a wheel (the wheel is a separate sprite: leave its place free), centred at (512, 560) and about 900 px
   across, with a brass axle hub in its middle and a small dynamo with copper windings beside the hub, wired to the
   wall. In the lower part: a gnawed cheese rind, scattered seeds and wood shavings on the floor, a small dented water
   bottle clipped to the right wall, a tiny cot made of a sardine tin. No rat, no wheel, no text.
3. `wheel.png`, square 1024 x 1024, background flat pure magenta #FF00FF.
   A brass rodent wheel seen straight from the front, a flat circle filling about 95 % of the canvas, a ring of rungs
   around the rim, six thin spokes to a central hub, centred exactly so it can rotate around the middle. One spoke has
   a patch of cloth tape so that the turning shows. Between the spokes: flat magenta.
4. `rat.png`, landscape 1536 x 1024, background flat pure green #00FF00 (no green on the rat).
   **Six frames of one rat** in a strict 3 x 2 grid of equal cells (512 x 512 each), the rat the same size and centred
   the same way in every cell, his feet on a common line near each cell's bottom (about 88 % down):
   - cells 1-4 (row 1 left to right, then row 2 left) are **four frames of one run cycle**, side
     profile running to the right; the body stays in place, only the legs, a little bounce, the ears and the tail
     change;
   - cell 5: the rat sitting up on his haunches, cleaning his whiskers with his front paws;
   - cell 6: the rat curled up asleep, tail wrapped round him.
   The rat: a scruffy, lean **charcoal-grey sewer rat with a white chest blaze**, one notched ear, a long scaly
   grey-pink tail, beady black eyes, and tiny brass goggles pushed up on his head (the only goblin touch). Painted in
   the same painterly game style as the TV, a real rat, not a cartoon mascot. He must not touch the cell borders.
5. `parts.png`, landscape 1536 x 1024, background flat pure magenta #FF00FF.
   Small separate sprites in a strict 4 x 3 grid of equal cells (384 x 341 each), each sprite centred in its cell and
   well apart from the others, never touching a cell border. Row by row:
   - row 1: a DIP slide switch body (small dark rectangular block with a brass slider) with the slider **up**; the same
     switch with the slider **down**; a brass three-pair pin header (six short pins in a 3 x 2 grid, top view);
     a jumper cap (small black plastic block with a brass top, sized to cover one pin pair);
   - row 2: a round brass solder pad button, raised; the same pad pressed in (darker, sunk); a small brass pull ring on
     a riveted tab; a small brass hatch latch (a hook on a riveted plate), closed;
   - row 3: the same latch open (hook lifted); the back of the hatch: a tall narrow strip (aspect 1 : 8, as tall as
     the cell allows) of plain riveted copper with brass edges and two hinge knuckles on its LEFT edge, foreshortened;
     the back of the circuit board: a tall narrow strip (aspect 1 : 6) of brownish-olive board underside with solder
     joints and clipped wire legs, two hinge knuckles on its RIGHT edge, foreshortened; the last cell empty.

## Deliver
The five PNGs above at the top of this folder, attempts in `raw/`, the exact prompts in `prompts-hatch.txt` under each
file name. Report in Czech, short, with the file list and pixel sizes.
