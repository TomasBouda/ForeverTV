# Brief: the backs of the two doors, full width

Paint with your image generation tool (image_gen). Never draw anything with code. If image generation fails, say so
with the exact error and stop. Up to 2 tries per image; keep the best. Do not commit.

`tv-reference.png` is Gazzik's TV; its vertical control column on the right is a door that swings open 180 degrees to
the right, so the viewer then sees its **inner side**. `board.png` is the circuit board behind it, also a door that
swings 180 degrees to the right, showing its **underside**. The thin strips in `parts.png` row 3 were too narrow: the
open doors must have their full width. Same painterly style as `tv-reference.png` and `style-reference.png`: warm brass,
reddish copper, dark outlines, domed rivets, light from the upper left, straight front view, no perspective. No text,
letters or numbers, no logos, no people.

1. `hatch-back.png`, portrait 1024 x 1536, background flat pure magenta #FF00FF. The inner side of the column door,
   filling a centred tall rectangle of about 700 x 1520 px (aspect 0.46), magenta only left and right of it:
   a riveted copper plate with a brass rim, darker and more worn than the outside, a few braces, soldered wire
   clips, the round backs of the knob and bulb sockets near the top, the back of the speaker grille (a round
   perforated cup) near the bottom, three brass hinge knuckles on its **LEFT** edge. The **middle 40 % of the height
   must be plain and uniform vertically** (just the plate, its two side rims and nothing else), because the game
   stretches that band to any height.
2. `board-back.png`, portrait 1024 x 1536, background flat pure magenta #FF00FF. The underside of the circuit board,
   filling a centred tall rectangle of about 700 x 1520 px: brownish-olive board underside in the same riveted brass
   frame as `board.png`, rows of silver solder joints, clipped wire legs, a few jumper wires, one handwritten-looking
   scribble mark (no letters), two brass hinge knuckles on its **LEFT** edge.

Save both at the top of this folder, attempts in `raw/`, the exact prompts appended to `prompts-hatch.txt` under each
file name. Report in Czech, short.
