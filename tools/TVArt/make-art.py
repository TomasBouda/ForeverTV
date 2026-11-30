"""Build slice-safe painted TV textures, uncompressed BGRA TGA files and an offline contact sheet.

Run from any directory: py tools/TVArt/make-art.py (Python 3 + Pillow + NumPy).
The saved image-generation masters are never modified. The casing is the 0.1.0 painting (ADR 0014); the resize crank
(crank-gazzik-raw.png) and the slide-out panel's board, bay and rat (hatch/, ADR 0012) are later paintings on flat
magenta or green that the build keys out.
"""
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

HERE = Path(__file__).resolve().parent
ART = HERE.parent.parent / "addon" / "ForeverTV" / "art"
LANCZOS = Image.Resampling.LANCZOS


def write_tga(image, path):
    w, h = image.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    pixels = image.tobytes("raw", "BGRA")
    path.write_bytes(header + b"".join(pixels[y*w*4:(y+1)*w*4] for y in range(h-1, -1, -1)))
    assert len(path.read_bytes()) == 18 + w * h * 4
    with Image.open(path) as decoded:
        assert decoded.convert("RGBA").tobytes() == image.tobytes(), "TGA round-trip or orientation mismatch"


def uniform(image, axis):
    """Replicate a painted profile, without stretching screws or painted grain."""
    w, h = image.size
    if axis == "x":
        return image.crop((w // 2, 0, w // 2 + 1, h)).resize((w, h))
    return image.crop((0, h // 2, w, h // 2 + 1)).resize((w, h))


def blend_end(image, profile, side, count=5):
    """Meet a uniform middle exactly at each cap boundary; preserve painted cap interiors."""
    result = image.copy()
    for i in range(count):
        weight = (count - i) / count
        if side in ("left", "right"):
            x = i if side == "left" else image.width - 1 - i
            strip = Image.blend(image.crop((x, 0, x+1, image.height)), profile, weight)
            result.paste(strip, (x, 0))
        else:
            y = i if side == "top" else image.height - 1 - i
            strip = Image.blend(image.crop((0, y, image.width, y+1)), profile, weight)
            result.paste(strip, (0, y))
    return result


def key_magenta(rgb):
    """Alpha from the distance to #FF00FF; unmix the magenta from soft edges and pull the purple spill back."""
    a = np.asarray(rgb, dtype=np.float64)
    distance = np.sqrt((255 - a[..., 0]) ** 2 + a[..., 1] ** 2 + (255 - a[..., 2]) ** 2)
    alpha = np.clip((distance - 70) / 90, 0, 1)
    alpha[alpha < 0.04] = 0
    alpha[alpha > 0.98] = 1
    safe = np.maximum(alpha, 1e-3)[..., None]
    colour = np.clip((a - (1 - alpha[..., None]) * np.array([255.0, 0.0, 255.0])) / safe, 0, 255)
    # Spill: blue above green is the magenta cast on brass and copper. Edges lose it, the body keeps 30 %.
    g, b = colour[..., 1], colour[..., 2]
    excess = np.clip(b - g, 0, None)
    colour[..., 2] = b - np.where(alpha < 1, excess, excess * 0.7)
    rgba = np.dstack([colour, alpha * 255]).round().astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def build():
    master = Image.open(HERE / "tv-painted.png").convert("RGBA")
    assert master.size == (1254, 1254), "Crop contract requires the saved 1254-square master"

    def crop(box, size):
        return master.crop(box).resize(size, LANCZOS)

    # The master is art, not an exact generated grid: these measured bounds exclude its empty aperture.
    rails = Image.new("RGBA", (256, 128))
    for y, height, source_top, source_bottom, sample_x in ((0, 28, 322, 425, 270), (32, 22, 1126, 1218, 270)):
        middle = uniform(crop((sample_x, source_top, sample_x+1, source_bottom), (174, height)), "x")
        profile = middle.crop((0, 0, 1, height))
        left = crop((24, source_top, 114, source_bottom), (22, height))
        right = crop((958, source_top, 1232, source_bottom), (60, height))
        rails.paste(blend_end(left, profile, "right"), (0, y))
        rails.paste(middle, (22, y))
        rails.paste(blend_end(right, profile, "left"), (196, y))
    left = uniform(crop((24, 800, 114, 801), (22, 64)), "y")
    rails.paste(left, (0, 64))

    controls = Image.new("RGBA", (64, 256))
    # The complete dials are separate fixed sprites, on an uninterrupted painted brass column.
    middle = uniform(crop((958, 832, 1232, 833), (60, 4)), "y")
    top = middle.resize((60, 124))
    bottom = crop((958, 923, 1232, 1126), (60, 64))
    row = middle.crop((0, 0, 60, 1))
    controls.paste(blend_end(top, row, "bottom"), (0, 0))
    controls.paste(middle, (0, 128))
    controls.paste(blend_end(bottom, row, "top"), (0, 160))
    # The 4-row middle is stretched over up to hundreds of pixels; texture filtering reads the rows round it, so the
    # unused rows above and below it repeat the same brass row instead of staying transparent.
    for y in list(range(124, 128)) + list(range(132, 160)):
        controls.paste(row, (0, y))

    switch_master = Image.open(HERE / "controls-painted.png").convert("RGBA")
    assert switch_master.size == (1254, 1254), "Control crop contract requires the saved square master"
    switches = Image.new("RGBA", (128, 128))
    # Equal square crops keep both round knob states aligned and preserve transparent edge clearance.
    for box, size, destination in (
        ((60, 60, 560, 560), (60, 60), (2, 2)),
        ((688, 60, 1188, 560), (60, 60), (66, 2)),
        ((168, 672, 452, 1162), (30, 52), (17, 70)),
    ):
        switches.paste(switch_master.crop(box).resize(size, LANCZOS), destination)
    # The resize crank is Codex's painting (ADR 0012), keyed off magenta and centred in its 64 px cell.
    crank = key_magenta(Image.open(HERE / "crank-gazzik-raw.png").convert("RGB"))
    crank = crank.crop(crank.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
    crank = crank.convert("RGBa")
    crank.thumbnail((56, 56), LANCZOS)
    crank = crank.convert("RGBA")
    switches.alpha_composite(crank, (64 + (64 - crank.width) // 2, 64 + (64 - crank.height) // 2))

    # The volume knob (ADR 0013): the TUNE knob with a copper dial, baked at the 11 volume steps so that the pointer
    # turns from 7:30 (0) to 4:30 (10) without texture rotation. Cell n of the 4 x 3 grid is step n.
    knob = switch_master.crop((60, 60, 560, 560))
    pixels = knob.load()
    for y in range(knob.height):
        for x in range(knob.width):
            if (x - 250) ** 2 + (y - 250) ** 2 < 165 ** 2:
                r, g, b, a = pixels[x, y]
                pixels[x, y] = (min(255, int(r * 1.02)), int(g * 0.72), int(b * 0.62), a)
    volume = Image.new("RGBA", (256, 256))
    for step in range(11):
        # The painted pointer points at 10:30 (-45 degrees); PIL turns counterclockwise.
        turned = knob.rotate(-(-135 + 27 * step + 45), resample=Image.BICUBIC).resize((60, 60), LANCZOS)
        volume.paste(turned, ((step % 4) * 64 + 2, (step // 4) * 64 + 2))

    antenna = crop((82, 18, 372, 316), (128, 128))
    badge = Image.new("RGBA", (256, 32))
    badge.paste(crop((362, 330, 765, 416), (146, 24)), (0, 0))
    textures = {"rails": rails, "controls": controls, "antenna": antenna, "badge": badge, "switches": switches,
                "volume": volume}
    # Generation can leave saturated colour in antialiased cutout fringes. Keep those fringes brass;
    # only the speaker's interior is allowed a green jewel. Alpha and the painted master stay intact.
    for name, image in textures.items():
        for y in range(image.height):
            for x in range(image.width):
                if name == "controls" and 12 <= x < 50 and 164 <= y < 190:
                    continue
                r, g, b, a = image.getpixel((x, y))
                if r < 70 and g > 200:
                    g = min(190, r + 60)
                if r > 200 and g < 70 and b > 200:
                    b = 100
                image.putpixel((x, y), (r, g, b, a))
    ART.mkdir(parents=True, exist_ok=True)
    for name, image in textures.items():
        image.save(HERE / (name + ".png"))
        write_tga(image, ART / (name + ".tga"))
    (ART / "column.tga").unlink(missing_ok=True)
    build_hatch()

    # Stretch contracts are exact, including RGBA, rather than approximate visual similarities.
    for y, h in ((0, 28), (32, 22)):
        sample = rails.crop((22, y, 23, y+h)).tobytes()
        assert all(rails.crop((x, y, x+1, y+h)).tobytes() == sample for x in range(22, 196))
    assert all(left.crop((0, y, 22, y+1)).tobytes() == left.crop((0, 0, 22, 1)).tobytes() for y in range(64))
    assert all(controls.crop((0, y, 60, y+1)).tobytes() == row.tobytes() for y in range(128, 132))
    # A stronger check than the boundary rule: only the fixed speaker section may contain marker-like green.
    def marker_colour(pixel):
        r, g, b, a = pixel
        return a > 0 and ((r > 200 and g < 70 and b > 200) or (r < 70 and g > 200))
    assert not any(marker_colour(p) for p in rails.getdata())
    assert not any(marker_colour(p) for p in controls.crop((0, 0, 60, 132)).getdata())
    assert not any(marker_colour(p) for p in controls.crop((0, 160, 8, 224)).getdata())
    assert not any(marker_colour(p) for p in switches.getdata())
    assert not any(marker_colour(p) for p in volume.getdata())
    preview(textures)
    print("Built 8 power-of-two RGBA PNG / uncompressed 32-bit TGA pairs; uniform stretch and edge palette checks passed.")


# The service hatch (ADR 0012): paintings in hatch/, cut into hatch.tga (512 x 256) and bits.tga (256 x 256).
# Boxes are (left, top, right, bottom) in the atlas and must match ATLAS in ForeverTV.lua.
HATCH = {"board": (0, 0, 102, 222), "bay": (104, 0, 206, 222), "hatchBackTop": (208, 0, 322, 74),
         "hatchBackBottom": (208, 76, 322, 150), "hatchBackTile": (208, 156, 322, 160), "boardBack": (324, 0, 426, 222)}
BITS = {"wheel": (0, 0, 88, 88),
        "rat1": (90, 0, 146, 56), "rat2": (146, 0, 202, 56), "rat3": (200, 0, 256, 56),
        "rat4": (90, 58, 146, 114), "ratIdle": (146, 58, 202, 114), "ratSleep": (200, 58, 256, 114),
        "dipUp": (0, 120, 12, 144), "dipDown": (14, 120, 26, 144), "pins": (28, 120, 64, 148),
        "jumper": (66, 120, 78, 134), "pad": (80, 120, 102, 142), "padDown": (104, 120, 126, 142),
        "ring": (128, 120, 148, 140), "latch": (150, 120, 168, 148), "latchOpen": (170, 120, 188, 148)}
# parts.png: a 4 x 3 grid, row by row; None is the empty cell.
PARTS = ["dipUp", "dipDown", "pins", "jumper", "pad", "padDown", "ring", "latch", "latchOpen", None, None, None]


def key_green(rgb):
    """Alpha from the distance to #00FF00 (the rat is painted on green because of his pink tail and ears)."""
    a = np.asarray(rgb, dtype=np.float64)
    distance = np.sqrt(a[..., 0] ** 2 + (255 - a[..., 1]) ** 2 + a[..., 2] ** 2)
    alpha = np.clip((distance - 70) / 90, 0, 1)
    alpha[alpha < 0.04] = 0
    alpha[alpha > 0.98] = 1
    safe = np.maximum(alpha, 1e-3)[..., None]
    colour = np.clip((a - (1 - alpha[..., None]) * np.array([0.0, 255.0, 0.0])) / safe, 0, 255)
    r, g, b = colour[..., 0], colour[..., 1], colour[..., 2]
    colour[..., 1] = np.minimum(g, np.maximum(r, b) + np.where(alpha < 1, 0, 25))
    return Image.fromarray(np.dstack([colour, alpha * 255]).round().astype(np.uint8), "RGBA")


def opaque_bbox(image):
    return image.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()


def fit(image, size, stretch=False, bottom=False):
    """Scale premultiplied into size: stretched to it, or contained and centred (or standing on its bottom)."""
    w, h = size
    if stretch:
        return image.convert("RGBa").resize(size, LANCZOS).convert("RGBA")
    k = min(w / image.width, h / image.height)
    scaled_image = image.convert("RGBa").resize((max(1, round(image.width * k)), max(1, round(image.height * k))),
                                                LANCZOS).convert("RGBA")
    out = Image.new("RGBA", size)
    y = h - scaled_image.height if bottom else (h - scaled_image.height) // 2
    out.alpha_composite(scaled_image, ((w - scaled_image.width) // 2, y))
    return out


def build_hatch():
    src = HERE / "hatch"
    sprites = {}
    board = key_magenta(Image.open(src / "board.png").convert("RGB"))
    # Painted with its hinges on the left; the game hinges it on the right, so that its open back never covers the frame.
    sprites["board"] = ImageOps.mirror(board.crop(opaque_bbox(board)))
    back = key_magenta(Image.open(src / "board-back.png").convert("RGB"))
    sprites["boardBack"] = back.crop(opaque_bbox(back))
    # The inside of the column door: a top and a bottom piece, and a band from the plain middle that the game stretches.
    inner = key_magenta(Image.open(src / "hatch-back.png").convert("RGB"))
    inner = inner.crop(opaque_bbox(inner))
    inner = inner.convert("RGBa").resize((114, round(inner.height * 114 / inner.width)), LANCZOS).convert("RGBA")
    middle = round(inner.height * 0.4)  # plain plate between the hinge knuckles
    sprites["hatchBackTop"] = inner.crop((0, 0, 114, 74))
    sprites["hatchBackBottom"] = inner.crop((0, inner.height - 74, 114, inner.height))
    sprites["hatchBackTile"] = inner.crop((0, middle - 2, 114, middle + 2))
    bay = key_magenta(Image.open(src / "bay.png").convert("RGB"))
    sprites["bay"] = bay.crop(opaque_bbox(bay))
    wheel = key_magenta(Image.open(src / "wheel.png").convert("RGB"))
    sprites["wheel"] = wheel.crop(opaque_bbox(wheel))
    # The rat: six cells cropped to their common box, so that the frames line up.
    rat = key_green(Image.open(src / "rat.png").convert("RGB"))
    cw, ch = rat.width // 3, rat.height // 2
    cells = [rat.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for r in range(2) for c in range(3)]
    boxes = [opaque_bbox(cell) for cell in cells]
    common = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    for name, cell in zip(("rat1", "rat2", "rat3", "rat4", "ratIdle", "ratSleep"), cells):
        sprites[name] = cell.crop(common)
    parts = key_magenta(Image.open(src / "parts.png").convert("RGB"))
    pw, ph = parts.width // 4, parts.height // 3
    for index, name in enumerate(PARTS):
        if name is None:
            continue
        cell = parts.crop(((index % 4) * pw, (index // 4) * ph, (index % 4 + 1) * pw, (index // 4 + 1) * ph))
        sprites[name] = cell.crop(opaque_bbox(cell))

    hatch = Image.new("RGBA", (512, 256))
    bits = Image.new("RGBA", (256, 256))
    stretched = {"board", "bay", "boardBack", "hatchBackTop", "hatchBackBottom", "hatchBackTile"}
    for atlas, boxes_ in ((hatch, HATCH), (bits, BITS)):
        for name, (l, t, r, b) in boxes_.items():
            piece = fit(sprites[name], (r - l, b - t), stretch=name in stretched, bottom=name.startswith("rat"))
            atlas.alpha_composite(piece, (l, t))
    # The plain band is stretched in the game; repeat it above and below so that filtering pulls in no transparency.
    band = hatch.crop((208, 156, 322, 160))
    for y in range(152, 168, 4):
        hatch.paste(band, (208, y))
    for name, image in (("hatch", hatch), ("bits", bits)):
        image.save(HERE / f"{name}.png")
        write_tga(image, ART / f"{name}.tga")


def preview(textures):
    sheet = Image.new("RGBA", (1500, 1120), (25, 29, 32, 255))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=17)
    small = ImageFont.load_default(size=12)

    def label(x, y, text, size=font):
        draw.text((x, y), text, font=size, fill="#efd69d")

    def paste_piece(name, box, destination, size):
        sheet.alpha_composite(textures[name].crop(box).resize(size, LANCZOS), destination)

    def tv(x, y, w, h, paused=False):
        # x/y is the ORIGINAL frame's top-left, with all original geometry retained.
        draw.rectangle((x, y, x+w-1, y+h-1), fill=(20, 20, 25))
        draw.rectangle((x+6, y+32, x+w-7, y+h-29), fill=(0, 0, 0))
        paste_piece("rails", (22,0,196,28), (x,y), (w,26))
        paste_piece("rails", (22,32,196,54), (x,y+h-22), (w,22))
        colours = [(255, 0, 255), (0, 255, 0), (0, 255, 255)]
        for mx, my, order in ((x+6,y+26,(0,1,2)), (x+w-24,y+26,(1,2,0)),
                              (x+6,y+h-28,(2,0,1)), (x+w-24,y+h-28,(0,2,1))):
            for i, c in enumerate(order):
                draw.rectangle((mx+i*6,my,mx+i*6+5,my+5), fill=colours[c])
        draw.rectangle((x+24,y+26,x+29,y+31), fill=colours[2 if paused else 1])
        for sy, height, dy in ((0,28,y-28),(32,22,y+h)):
            paste_piece("rails", (0,sy,22,sy+height), (x-22,dy), (22,height))
            paste_piece("rails", (22,sy,196,sy+height), (x,dy), (w,height))
            paste_piece("rails", (196,sy,256,sy+height), (x+w,dy), (60,height))
        paste_piece("rails", (0,64,22,128), (x-22,y), (22,h))
        paste_piece("controls", (0,0,60,124), (x+w,y), (60,124))
        paste_piece("controls", (0,128,60,132), (x+w,y+124), (60,h-188))
        paste_piece("controls", (0,160,60,224), (x+w,y+h-64), (60,64))
        sx = 64 if paused else 0
        paste_piece("switches", (sx,0,sx+64,64), (x+w+6,y+8), (48,48))
        paste_piece("switches", (0,64,64,128), (x+w+6,y+68), (48,48))
        paste_piece("switches", (64,64,128,128), (x+w+22,y+h-10), (32,32))
        paste_piece("antenna", (0,0,128,128), (x-12,y-132), (104,104))
        bx = x + (w+38-146)//2
        paste_piece("badge", (0,0,146,24), (bx,y-26), (146,24))
        draw.text((bx+40,y-20), "Gazzik's TV", font=small, fill="#482407", stroke_width=0)

    label(30, 20, "GAZZIK'S TV - painted brass + copper (the 0.1.0 casing)")
    label(30, 49, "Offline composition. TUNE toggles playback; power hides the frame; crank resizes; speaker sets the volume.", small)
    tv(60, 215, 652, 420)
    label(40, 680, "Default: original frame 652 x 420; rails 28 / 22 / 22 / 60 px")
    tv(850, 215, 252, 195, paused=True)
    label(830, 465, "Minimum: 252 x 195 / paused pointer", small)
    label(830, 485, "Fixed 124 px controls + 64 px speaker", small)
    label(830, 505, "7 px uniform middle; no detail stretches", small)
    paste_piece("switches", (0,0,64,64), (850,560), (96,96))
    paste_piece("switches", (64,0,128,64), (1010,560), (96,96))
    label(850, 660, "Playing", small)
    label(1010, 660, "Paused", small)
    label(40, 730, "DELIVERY TEXTURES (native resolution, transparent unused pixels)")
    for name, x, y in (("rails",40,800),("controls",380,800),("antenna",520,800),("badge",730,800),("switches",1050,800)):
        label(x, y-28, name + ".tga", small)
        sheet.alpha_composite(textures[name], (x,y))
    label(40, 1080, "Fixed corners | pixel-identical stretch profiles | green jewel restricted to speaker interior", small)
    sheet.convert("RGB").save(HERE / "preview.png")


if __name__ == "__main__":
    build()
