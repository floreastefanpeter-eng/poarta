#!/usr/bin/env python3
"""Titles and background for the store pictures.

    python3 tools/art/compose.py <renders> <out> ["GAME NAME"]

<renders> holds icon.png, gate.jpg, behind.jpg, line.jpg and, optionally,
desk.jpg (a real game screen). A new name only needs this step.
Font: Lilita One (SIL Open Font License).
"""
import math, pathlib, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

here = pathlib.Path(__file__).parent
renders, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
name = sys.argv[3] if len(sys.argv) > 3 else "FOOL THE GUARD!"
out.mkdir(parents=True, exist_ok=True)
NAVY, WHITE, GOLD = (24, 36, 66), (255, 255, 255), (255, 204, 62)


def font(size):
    return ImageFont.truetype(str(here / "fonts" / "LilitaOne.ttf"), size)


def title(picture, text, y, size, color=WHITE, tilt=2.5, width=0.92, x=0.5):
    """Fat letters with a dark outline and a drop edge, centred on x."""
    while font(size).getlength(text) > picture.width * width:
        size -= 2
    face, edge = font(size), max(6, size // 11)
    left, top, right, bottom = face.getbbox(text, stroke_width=edge)
    pad = 40
    layer = Image.new("RGBA", (right - left + pad * 2, bottom - top + pad * 2 + edge))
    draw = ImageDraw.Draw(layer)
    at = (pad - left, pad - top)
    draw.text((at[0], at[1] + edge), text, font=face, fill=NAVY, stroke_width=edge, stroke_fill=NAVY)
    draw.text(at, text, font=face, fill=color, stroke_width=edge, stroke_fill=NAVY)
    layer = layer.rotate(tilt, Image.BICUBIC, expand=True)
    picture.paste(layer, (int(picture.width * x - layer.width / 2), int(y - layer.height / 2)), layer)


def icon():
    size = 1536
    ground = Image.new("RGB", (size, size), (28, 168, 170))
    draw = ImageDraw.Draw(ground)
    cx, cy, rays = size * 0.5, size * 0.52, 22
    for ray in range(0, rays, 2):
        a, b = (2 * math.pi * (ray + k) / rays for k in (0, 1))
        far = size * 1.2
        draw.polygon([(cx, cy), (cx + far * math.cos(a), cy + far * math.sin(a)), (cx + far * math.cos(b), cy + far * math.sin(b))], fill=(74, 208, 200))
    glow = Image.radial_gradient("L").resize((size, size))
    ground = Image.composite(ground, Image.blend(ground, Image.new("RGB", ground.size, (255, 255, 255)), 0.55), glow.point(lambda v: min(255, int(v * 1.7))))
    people = Image.open(renders / "icon.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    alpha = people.getchannel("A")
    fat = alpha.filter(ImageFilter.GaussianBlur(11)).point(lambda v: 255 if v > 14 else 0).filter(ImageFilter.GaussianBlur(1.6))
    shadow = Image.new("L", fat.size)
    shadow.paste(fat, (0, 26))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18)).point(lambda v: v // 2)
    ground.paste(NAVY, (0, 0), shadow)
    ground.paste(WHITE, (0, 0), fat)
    ground.paste(people, (0, 0), people)
    ground.resize((1024, 1024), Image.LANCZOS).save(out / "icon.png")
    ground.resize((150, 150), Image.LANCZOS).save(out / "icon_small_preview.png")


def picture(source, target, lines):
    image = Image.open(renders / source).convert("RGB").resize((1920, 1080), Image.LANCZOS)
    for line in lines:
        title(image, **line)
    image.save(out / target, quality=93)


icon()
picture("gate.jpg", "1_title.jpg", [dict(text=name, y=205, size=250)])
picture("behind.jpg", "2_smuggler.jpg", [dict(text="DON'T GET CAUGHT!", y=150, size=190, color=GOLD, tilt=-2)])
picture("line.jpg", "3_friends.jpg", [
    dict(text="ONE GUARDS.", y=120, size=150, tilt=1.5),
    dict(text="THE REST SNEAK IN!", y=275, size=170, color=GOLD, tilt=1.5),
])
if (renders / "desk.jpg").exists():
    picture("desk.jpg", "4_guard.jpg", [
        dict(text="WHO IS", y=735, size=150, tilt=-2, x=0.63),
        dict(text="LYING?", y=890, size=190, tilt=-2, x=0.63, color=GOLD),
    ])
