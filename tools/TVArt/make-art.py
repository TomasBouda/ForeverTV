"""Build the Gazzik's TV casing textures (ADR 0011): uncompressed BGRA TGA atlases and an offline preview.

Run from any directory: py tools/TVArt/make-art.py (Python 3 + Pillow + NumPy).
The approved painting tv-gazzik-raw.png is never modified. It was generated on flat magenta (#FF00FF); the build
keys the magenta out, removes the magenta spill from the edges, crops the painted pieces and scales them by 0.4.
Cutting, keying, scaling and turning the painted knob are the only processing; no detail is drawn by code.
"""
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
ART = HERE.parent.parent / "addon" / "ForeverTV" / "art"
LANCZOS = Image.Resampling.LANCZOS
SCALE = 0.4

# The opening of the painting, widened to multiples of 5 so that every scaled piece has whole-pixel sizes.
# The addon frame sits exactly here; every piece lies outside it.
OPENING = (250, 245, 905, 595)

# Source rectangles (left, top, right, bottom), half-open, in the 1376 x 768 painting, all multiples of 5.
PIECES = {
    # Top band, y 115..245: corner, repeated tile (one outer and one bezel rivet, mid-lit), corner up to the gap.
    "top_left": (100, 115, 290, 245),
    "top_tile": (680, 115, 860, 245),
    "top_right": (840, 115, 1005, 245),
    # Bottom band, y 595..735: the corner holds the tape and a seam, the tile one outer and one bezel rivet.
    "bottom_left": (100, 595, 480, 735),
    "bottom_tile": (480, 595, 680, 735),
    "bottom_right": (840, 595, 1005, 735),
    # Left band, x 100..250: the top holds the solder seam, the bottom the end of the tape.
    "left_top": (100, 245, 250, 425),
    "left_tile": (100, 290, 250, 395),
    "left_bottom": (100, 485, 250, 595),
    # Right band, x 905..1005, between the opening and the control column.
    "right_top": (905, 245, 1005, 440),
    "right_tile": (905, 300, 1005, 400),
    "right_bottom": (905, 540, 1005, 595),
    # Overlays: the blank model plate (the addon writes "Gazzik's TV" on it) and the antenna with its dome.
    "plate": (475, 140, 680, 200),
    "antenna": (345, 15, 995, 130),
    # Control column, x 1005..1290: bulb, TUNE knob and power lever on top, speaker below, plain copper between.
    "column_top": (1005, 115, 1290, 505),
    "column_tile": (1005, 505, 1290, 515),
    "column_bottom": (1005, 515, 1290, 735),
}
KNOB_CENTRE, KNOB_RADIUS, KNOB_CELL = (1147.5, 312), 50, 160

# Where each scaled piece goes in its atlas (left, top).
RAILS = {
    "bottom_left": (0, 0), "bottom_tile": (152, 0), "bottom_right": (232, 0),
    "top_left": (298, 0), "top_tile": (374, 0), "top_right": (446, 0),
    "left_top": (0, 64), "left_tile": (60, 64), "left_bottom": (120, 64),
    "right_top": (180, 64), "right_tile": (220, 64), "right_bottom": (260, 64), "plate": (300, 64),
    "antenna": (0, 160),
}
COLUMN = {"column_top": (0, 0), "column_bottom": (0, 160), "column_tile": (0, 248)}


def write_tga(image, path):
    w, h = image.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    pixels = image.tobytes("raw", "BGRA")
    path.write_bytes(header + b"".join(pixels[y*w*4:(y+1)*w*4] for y in range(h-1, -1, -1)))
    assert len(path.read_bytes()) == 18 + w * h * 4
    with Image.open(path) as decoded:
        assert decoded.convert("RGBA").tobytes() == image.tobytes(), "TGA round-trip or orientation mismatch"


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


TILES = {"top_tile": "x", "bottom_tile": "x", "left_tile": "y", "right_tile": "y"}
OVERLAP = 20


def seamless(image, box, axis):
    """Cross-fade the painted run after the tile into its first OVERLAP pixels, so repeats meet without a seam."""
    left, top, right, bottom = box
    longer = image.crop((left, top, right + OVERLAP, bottom) if axis == "x" else (left, top, right, bottom + OVERLAP))
    a = np.asarray(longer, dtype=np.float64)
    if axis == "y":
        a = a.transpose(1, 0, 2)
    length = a.shape[1] - OVERLAP
    tile = a[:, :length].copy()
    weight = (np.arange(OVERLAP) + 0.5)[None, :, None] / OVERLAP
    tile[:, :OVERLAP] = a[:, length:] * (1 - weight) + a[:, :OVERLAP] * weight
    if axis == "y":
        tile = tile.transpose(1, 0, 2)
    return Image.fromarray(tile.round().astype(np.uint8), "RGBA")


def scaled(image, box, axis=None):
    size = (round((box[2] - box[0]) * SCALE), round((box[3] - box[1]) * SCALE))
    piece = seamless(image, box, axis) if axis else image.crop(box)
    # Resize premultiplied so the keyed edges do not pick up dark or purple halos.
    return piece.convert("RGBa").resize(size, LANCZOS).convert("RGBA")


def build():
    master = Image.open(HERE / "tv-gazzik-raw.png").convert("RGB")
    assert master.size == (1376, 768), "The crop contract needs the approved 1376 x 768 painting"
    keyed = key_magenta(master)
    # Only the dome may reach down into the top band from the antenna sprite; the rest of those rows is rail.
    antenna = np.asarray(keyed).copy()
    antenna[120:, :560, 3] = 0
    antenna[120:, 820:, 3] = 0
    keyed_antenna = Image.fromarray(antenna, "RGBA")
    # The top tile comes from under the dome; above the rail's top edge (y 125) it must stay empty.
    rail = np.asarray(keyed).copy()
    rail[:125, 560:840, 3] = 0
    keyed_rail = Image.fromarray(rail, "RGBA")
    sources = {"antenna": keyed_antenna, "top_tile": keyed_rail}

    pieces = {}
    for name, box in PIECES.items():
        assert all(v % 5 == 0 for v in box), name
        pieces[name] = scaled(sources.get(name, keyed), box, TILES.get(name))

    rails = Image.new("RGBA", (512, 256))
    for name, at in RAILS.items():
        rails.alpha_composite(pieces[name], at)
    column = Image.new("RGBA", (128, 256))
    for name, at in COLUMN.items():
        column.alpha_composite(pieces[name], at)

    # TUNE knob: the painted knob as it is (playing) and the same pixels turned a quarter clockwise (paused).
    # A soft circular mask keeps only the knob; the riveted ring round it stays the column's own painting.
    cx, cy = KNOB_CENTRE
    half = KNOB_CELL / 2
    knob = keyed.crop((round(cx - half), round(cy - half), round(cx + half), round(cy + half)))
    yy, xx = np.mgrid[0:KNOB_CELL, 0:KNOB_CELL]
    radius = np.sqrt((xx + 0.5 - half) ** 2 + (yy + 0.5 - half) ** 2)
    mask = Image.fromarray((np.clip(KNOB_RADIUS + 1 - radius, 0, 1) * 255).astype(np.uint8), "L")
    switches = Image.new("RGBA", (128, 128))
    for index, angle in enumerate((0, -90)):
        state = knob.rotate(angle, resample=Image.Resampling.BICUBIC, center=(half, half))
        state.putalpha(Image.composite(state.getchannel("A"), Image.new("L", state.size, 0), mask))
        switches.alpha_composite(state.convert("RGBa").resize((64, 64), LANCZOS).convert("RGBA"), (index * 64, 0))
    crank_master = HERE / "crank-gazzik-raw.png"
    if crank_master.exists():
        crank = key_magenta(Image.open(crank_master).convert("RGB"))
        crank = crank.crop(crank.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
        crank = crank.convert("RGBa")
        crank.thumbnail((56, 56), LANCZOS)
        crank = crank.convert("RGBA")
        switches.alpha_composite(crank, (64 + (64 - crank.width) // 2, 64 + (64 - crank.height) // 2))

    ART.mkdir(parents=True, exist_ok=True)
    for name, image in (("rails", rails), ("column", column), ("switches", switches)):
        image.save(HERE / f"{name}-gazzik.png")
        write_tga(image, ART / f"{name}.tga")
    for old in ("antenna", "badge", "controls"):
        (ART / f"{old}.tga").unlink(missing_ok=True)
    if (HERE / "hatch" / "parts.png").exists():
        build_hatch()
    preview(pieces, switches)
    for name, box in PIECES.items():
        print(f"{name:14} {box} -> {pieces[name].size}")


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
        image.save(HERE / f"{name}-gazzik.png")
        write_tga(image, ART / f"{name}.tga")


def preview(pieces, switches, width=652, height=420):
    """Assemble the casing round a frame of the default size the way ForeverTV.lua does, on mid-grey."""
    canvas = Image.new("RGBA", (width + 60 + 154 + 40, height + 52 + 56 + 120), (96, 96, 100, 255))
    fx, fy = 20 + 60, 92 + 52
    ImageDraw.Draw(canvas).rectangle((fx, fy, fx + width - 1, fy + height - 1), fill=(20, 20, 26, 255))

    def put(name, x, y, w=None, h=None):
        image = pieces[name]
        image = image.crop((0, 0, min(image.width, w or image.width), min(image.height, h or image.height)))
        canvas.alpha_composite(image, (round(x), round(y)))

    def across(name, x0, x1, y):
        for x in range(x0, x1, pieces[name].width):
            put(name, x, y, w=x1 - x)

    def down(name, x, y0, y1):
        for y in range(y0, y1, pieces[name].height):
            put(name, x, y, h=y1 - y)

    right, bottom = fx + width, fy + height
    put("top_left", fx - 60, fy - 52)
    across("top_tile", fx + 16, right - 26, fy - 52)
    put("top_right", right - 26, fy - 52)
    put("plate", fx + width / 2 - 41, fy - 42)
    put("antenna", fx + width / 2 - 93, fy - 92)
    put("bottom_left", fx - 60, bottom)
    across("bottom_tile", fx + 92, right - 26, bottom)
    put("bottom_right", right - 26, bottom)
    put("left_top", fx - 60, fy)
    down("left_tile", fx - 60, fy + 72, bottom - 44)
    put("left_bottom", fx - 60, bottom - 44)
    put("right_top", right, fy)
    down("right_tile", right, fy + 78, bottom - 22)
    put("right_bottom", right, bottom - 22)
    put("column_top", right + 40, fy - 52)
    down("column_tile", right + 40, fy + 104, bottom - 32)
    put("column_bottom", right + 40, bottom - 32)
    canvas.alpha_composite(switches.crop((64, 0, 128, 64)), (right + 40 + 25, fy - 52 + 50))
    canvas.alpha_composite(switches.crop((64, 64, 128, 128)), (right + 154 - 48, bottom + 56 - 40))
    canvas.save(HERE / "preview-gazzik.png")


if __name__ == "__main__":
    build()
