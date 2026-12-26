#!/usr/bin/env python3
"""Generate zFileTunnel-LF brand icon and 24-grid LCL toolbar glyphs.

Pure vector-style deterministic drawing with Pillow (no AI image generation).
Outputs:
  assets/zft_icon.svg
  assets/zft_icon_256.png + assets/zft_icon_64.png
  assets/zft.ico (16/24/32/48/64/128/256)
  assets/icons/ic_<name>_<16|24>_<light|dark|white>.png
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
ICONS = ASSETS / "icons"
ICONS.mkdir(parents=True, exist_ok=True)

SS = 8
GRID = 24
CANVAS = GRID * SS


def lerp(a: int, b: int, t: float) -> int:
    return int(round(a + (b - a) * t))


def brand_icon(size: int) -> Image.Image:
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    top = (18, 166, 152)
    bottom = (9, 104, 98)
    grad = Image.new("RGBA", (s, s))
    gp = grad.load()
    for y in range(s):
        t = y / max(1, s - 1)
        c = (lerp(top[0], bottom[0], t), lerp(top[1], bottom[1], t), lerp(top[2], bottom[2], t), 255)
        for x in range(s):
            gp[x, y] = c
    mask = Image.new("L", (s, s), 0)
    md = ImageDraw.Draw(mask)
    inset = int(s * 0.035)
    radius = int(s * 0.225)
    md.rounded_rectangle([inset, inset, s - inset, s - inset], radius=radius, fill=255)
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img)

    # Soft top highlight arc, kept subtle so 16px stays crisp.
    hi = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    hd = ImageDraw.Draw(hi)
    hd.rounded_rectangle(
        [inset + int(s * 0.02), inset + int(s * 0.015), s - inset - int(s * 0.02), int(s * 0.52)],
        radius=int(s * 0.2),
        fill=(255, 255, 255, 20),
    )
    img.alpha_composite(hi)

    # Two bold transfer arrows (up on the left, down on the right).
    white = (255, 255, 255, 255)
    w = int(s * 0.075)
    cap = int(w * 0.5)
    left_x = int(s * 0.365)
    right_x = int(s * 0.635)
    y_top = int(s * 0.265)
    y_bot = int(s * 0.735)
    head = int(s * 0.135)

    def line(x1: int, y1: int, x2: int, y2: int) -> None:
        d.line([(x1, y1), (x2, y2)], fill=white, width=w)
        for px, py in ((x1, y1), (x2, y2)):
            d.ellipse([px - cap, py - cap, px + cap, py + cap], fill=white)

    # Up arrow (left)
    line(left_x, y_bot, left_x, y_top + int(s * 0.02))
    line(left_x - head, y_top + head, left_x, y_top)
    line(left_x + head, y_top + head, left_x, y_top)
    # Down arrow (right)
    line(right_x, y_top, right_x, y_bot - int(s * 0.02))
    line(right_x - head, y_bot - head, right_x, y_bot)
    line(right_x + head, y_bot - head, right_x, y_bot)
    return img.resize((size, size), Image.Resampling.LANCZOS)


def save_brand() -> None:
    for sz in (16, 24, 32, 48, 64, 128, 256):
        im = brand_icon(sz)
        if sz == 256:
            im.save(ASSETS / "zft_icon_256.png")
        if sz == 64:
            im.save(ASSETS / "zft_icon_64.png")
    base = brand_icon(128)
    base.save(
        ASSETS / "zft.ico",
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128)],
        bitmap_format="bmp",
    )
    (ASSETS / "zft_icon.svg").write_text(
        """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" role="img" aria-label="zFileTunnel">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#12A698"/>
      <stop offset="1" stop-color="#096862"/>
    </linearGradient>
  </defs>
  <rect x="9" y="9" width="238" height="238" rx="58" fill="url(#g)"/>
  <g fill="none" stroke="#FFFFFF" stroke-width="19" stroke-linecap="round" stroke-linejoin="round">
    <path d="M93 188V78"/><path d="M59 110L93 76L127 110"/>
    <path d="M163 68V178"/><path d="M129 146L163 180L197 146"/>
  </g>
</svg>
""",
        encoding="utf-8",
    )


PALETTES = {
    "light": (31, 46, 43, 255),
    "dark": (230, 239, 236, 255),
    "white": (255, 255, 255, 255),
}


def stroke(d: ImageDraw.ImageDraw, pts: list[tuple[float, float]], color, width: int) -> None:
    p = [(x * SS, y * SS) for x, y in pts]
    d.line(p, fill=color, width=width * SS, joint="curve")
    r = width * SS / 2
    for x, y in p:
        d.ellipse([x - r, y - r, x + r, y + r], fill=color)


def poly(d: ImageDraw.ImageDraw, pts, color, width=2) -> None:
    stroke(d, pts, color, width)


def glyph(name: str, color) -> Image.Image:
    im = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    w = 2
    if name == "upload":
        poly(d, [(12, 17), (12, 4)], color, w)
        poly(d, [(7, 9), (12, 4), (17, 9)], color, w)
        poly(d, [(4, 20), (20, 20)], color, w)
    elif name == "download":
        poly(d, [(12, 4), (12, 17)], color, w)
        poly(d, [(7, 12), (12, 17), (17, 12)], color, w)
        poly(d, [(4, 20), (20, 20)], color, w)
    elif name == "folder-plus":
        poly(d, [(3, 7), (3, 19), (21, 19), (21, 9), (12, 9), (10, 6), (3, 6), (3, 7)], color, w)
        poly(d, [(12, 12), (12, 16)], color, w)
        poly(d, [(10, 14), (14, 14)], color, w)
    elif name == "rename":
        poly(d, [(4, 20), (8, 19), (19, 8), (16, 5), (5, 16), (4, 20)], color, w)
        poly(d, [(14, 7), (17, 10)], color, w)
    elif name == "trash":
        poly(d, [(4, 7), (20, 7)], color, w)
        poly(d, [(9, 7), (9, 4), (15, 4), (15, 7)], color, w)
        poly(d, [(6, 7), (7, 20), (17, 20), (18, 7)], color, w)
        poly(d, [(10, 11), (10, 16)], color, w)
        poly(d, [(14, 11), (14, 16)], color, w)
    elif name == "refresh":
        poly(d, [(20, 8), (16, 4), (8, 4), (4, 8), (4, 16), (8, 20), (16, 20), (20, 16)], color, w)
        poly(d, [(20, 4), (20, 8), (16, 8)], color, w)
    elif name == "arrow-up":
        poly(d, [(12, 20), (12, 5)], color, w)
        poly(d, [(6, 11), (12, 5), (18, 11)], color, w)
    elif name == "chevron-up":
        poly(d, [(6, 15), (12, 9), (18, 15)], color, w)
    elif name == "chevron-down":
        poly(d, [(6, 9), (12, 15), (18, 9)], color, w)
    elif name == "theme":
        d.ellipse([4 * SS, 4 * SS, 20 * SS, 20 * SS], outline=color, width=w * SS)
        d.pieslice([4 * SS, 4 * SS, 20 * SS, 20 * SS], start=90, end=270, fill=color)
    elif name == "terminal":
        poly(d, [(4, 5), (20, 5), (20, 19), (4, 19), (4, 5)], color, w)
        poly(d, [(8, 10), (11, 13), (8, 16)], color, w)
        poly(d, [(13, 16), (17, 16)], color, w)
    elif name == "help":
        d.ellipse([4 * SS, 4 * SS, 20 * SS, 20 * SS], outline=color, width=w * SS)
        poly(d, [(9, 9), (12, 6.5), (15, 9), (12, 12), (12, 14)], color, w)
        d.ellipse([11 * SS, 16 * SS, 13 * SS, 18 * SS], fill=color)
    elif name == "plug":
        poly(d, [(9, 3), (9, 8)], color, w)
        poly(d, [(15, 3), (15, 8)], color, w)
        poly(d, [(6, 8), (18, 8), (18, 12), (15, 15), (15, 20)], color, w)
        poly(d, [(6, 8), (6, 12), (9, 15), (9, 20)], color, w)
    elif name == "unplug":
        poly(d, [(9, 3), (9, 8)], color, w)
        poly(d, [(15, 3), (15, 8)], color, w)
        poly(d, [(6, 8), (18, 8), (18, 12), (15, 15), (15, 20)], color, w)
        poly(d, [(6, 8), (6, 12), (9, 15), (9, 20)], color, w)
        poly(d, [(3, 21), (21, 3)], color, w)
    elif name == "copy":
        poly(d, [(8, 8), (20, 8), (20, 20), (8, 20), (8, 8)], color, w)
        poly(d, [(5, 16), (4, 16), (4, 4), (16, 4), (16, 5)], color, w)
    elif name == "x":
        poly(d, [(6, 6), (18, 18)], color, w)
        poly(d, [(18, 6), (6, 18)], color, w)
    elif name == "log":
        poly(d, [(5, 6), (19, 6)], color, w)
        poly(d, [(5, 12), (19, 12)], color, w)
        poly(d, [(5, 18), (15, 18)], color, w)
    return im


def save_glyphs() -> None:
    names = [
        "upload", "download", "folder-plus", "rename", "trash", "refresh",
        "arrow-up", "chevron-up", "chevron-down", "theme", "terminal", "help",
        "plug", "unplug", "copy", "x", "log",
    ]
    for name in names:
        for variant, color in PALETTES.items():
            master = glyph(name, color)
            for sz in (16, 24):
                out = master.resize((sz, sz), Image.Resampling.LANCZOS)
                out.save(ICONS / f"ic_{name}_{sz}_{variant}.png")


def main() -> None:
    save_brand()
    save_glyphs()
    print("icons generated:", len(list(ICONS.glob('*.png'))), "glyphs + brand assets")


if __name__ == "__main__":
    main()