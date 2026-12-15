"""Draws the MandiMitra launcher icon + splash logo (original artwork, no logos used).

  py -3.13 tool/make_icon.py      (from app/)

Writes assets/branding/: icon.png (1024, full-bleed green, legacy launcher icon),
icon_foreground.png (1024, transparent, motif inside the 66% adaptive-icon safe zone),
splash_logo.png (768, transparent, for flutter_native_splash) and icon.svg (vector source).
Motif: a white leaf (the crop) holding a rupee sign (money in hand). Needs Pillow.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "assets" / "branding"
FONT = Path(__file__).resolve().parents[1] / "assets" / "fonts" / "NotoSans-Bold.ttf"
GREEN = (27, 94, 32, 255)       # theme primary 0xFF1B5E20
LIGHT = (67, 160, 71, 255)      # leaf vein / accent
WHITE = (255, 255, 255, 255)
SS = 4                          # supersampling for smooth edges


def leaf_points(cx, cy, length, width, angle_deg, n=90):
    """A pointed leaf (lens shape) centred on (cx, cy), tilted by angle."""
    pts = []
    a = math.radians(angle_deg)
    for i in range(n + 1):                       # upper edge tip -> tip
        t = -1 + 2 * i / n
        x, y = t * length / 2, -(1 - t * t) ** 0.85 * width / 2
        pts.append((x, y))
    for i in range(n + 1):                       # lower edge back
        t = 1 - 2 * i / n
        x, y = t * length / 2, (1 - t * t) ** 0.85 * width / 2
        pts.append((x, y))
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]


def motif(draw, size, scale):
    """Leaf + stem + rupee, drawn in a size x size box, motif occupying `scale` of it."""
    c = size / 2
    L, W = size * 0.78 * scale, size * 0.50 * scale
    # stem from the bottom-left end of the leaf
    a = math.radians(-45)
    tip = (c - math.cos(a) * L / 2, c - math.sin(a) * L / 2)
    stem_end = (tip[0] - size * 0.07 * scale, tip[1] + size * 0.07 * scale)
    draw.line([tip, stem_end], fill=WHITE, width=int(size * 0.035 * scale))
    draw.polygon(leaf_points(c, c, L, W, -45), fill=WHITE)
    # rupee sign in the middle of the leaf
    font = ImageFont.truetype(str(FONT), int(size * 0.40 * scale))
    box = draw.textbbox((0, 0), "₹", font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    draw.text((c - w / 2 - box[0], c - h / 2 - box[1]), "₹", font=font, fill=GREEN)


def render(size, background, scale):
    big = size * SS
    im = Image.new("RGBA", (big, big), GREEN if background else (0, 0, 0, 0))
    motif(ImageDraw.Draw(im), big, scale)
    return im.resize((size, size), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    render(1024, True, 0.92).save(OUT / "icon.png")
    render(1024, False, 0.62).save(OUT / "icon_foreground.png")   # adaptive: keep inside 66%
    render(768, False, 0.80).save(OUT / "splash_logo.png")
    (OUT / "icon.svg").write_text(SVG, encoding="utf-8")
    # preview strip at launcher sizes
    strip = Image.new("RGBA", (48 + 72 + 96 + 192 + 50, 200), (240, 240, 240, 255))
    x = 10
    for s in (48, 72, 96, 192):
        strip.paste(render(s, True, 0.92), (x, 4))
        x += s + 10
    strip.save(OUT.parent.parent / "build" / "icon_preview.png") if (OUT.parent.parent / "build").exists() else None
    print("wrote", ", ".join(p.name for p in sorted(OUT.iterdir())))


SVG = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <!-- MandiMitra icon source (vector). PNGs are drawn by tool/make_icon.py. -->
  <rect width="1024" height="1024" fill="#1B5E20"/>
  <g transform="rotate(-45 512 512)">
    <path d="M144 512 C 300 290, 724 290, 880 512 C 724 734, 300 734, 144 512 Z" fill="#FFFFFF"/>
  </g>
  <line x1="252" y1="772" x2="186" y2="838" stroke="#FFFFFF" stroke-width="33" stroke-linecap="round"/>
  <text x="512" y="512" font-family="Noto Sans, sans-serif" font-weight="700" font-size="376"
        fill="#1B5E20" text-anchor="middle" dominant-baseline="central">&#8377;</text>
</svg>
"""

if __name__ == "__main__":
    main()
