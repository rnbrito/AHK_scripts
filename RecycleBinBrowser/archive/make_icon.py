"""Draws RecycleBinBrowser.ico (16 to 256 px) and icon-preview.png into the current folder: a blue
recycle bin with a white recycle arrow ring and a magnifying glass at the bottom right.
16-24 px use a simplified drawing. Needs Pillow. Not needed to run the script."""
import math
from PIL import Image, ImageDraw

SS = 8
DARK = (30, 34, 44, 255)
BIN = (66, 133, 214, 255)        # bin body
BIN_D = (40, 96, 170, 255)       # lid / ribs
WHITE = (255, 255, 255, 255)
GLASS = (225, 240, 255, 255)
HANDLE = (196, 120, 40, 255)


def bin_body(d, size, s, simple):
    t = max(0.6, size * 0.035)
    # lid
    lx0, lx1, ly0, ly1 = size * 0.10, size * 0.74, size * 0.09, size * 0.24
    d.rounded_rectangle([lx0 * s, ly0 * s, lx1 * s, ly1 * s], radius=size * 0.03 * s, fill=DARK)
    d.rounded_rectangle([(lx0 + t) * s, (ly0 + t) * s, (lx1 - t) * s, (ly1 - t) * s], radius=size * 0.02 * s, fill=BIN_D)
    # handle on the lid
    hx0, hx1 = size * 0.33, size * 0.51
    d.rounded_rectangle([hx0 * s, (ly0 - size * 0.06) * s, hx1 * s, (ly0 + t) * s], radius=size * 0.02 * s, fill=DARK)
    if not simple:
        d.rectangle([(hx0 + t) * s, (ly0 - size * 0.06 + t) * s, (hx1 - t) * s, ly0 * s], fill=BIN_D)
    # body: trapezoid
    bx0, bx1, by0, by1 = size * 0.14, size * 0.70, size * 0.26, size * 0.92
    inset = size * 0.05
    outer = [(bx0 * s, by0 * s), (bx1 * s, by0 * s), ((bx1 - inset) * s, by1 * s), ((bx0 + inset) * s, by1 * s)]
    d.polygon(outer, fill=DARK)
    inner = [((bx0 + t) * s, (by0 + t) * s), ((bx1 - t) * s, (by0 + t) * s),
             ((bx1 - inset - t * 0.8) * s, (by1 - t) * s), ((bx0 + inset + t * 0.8) * s, (by1 - t) * s)]
    d.polygon(inner, fill=BIN)
    # recycle ring: three arrows on a circle
    cx, cy = (bx0 + bx1) / 2, by0 + (by1 - by0) * 0.50
    r = size * (0.15 if simple else 0.14)
    w = max(1.5, size * (0.06 if simple else 0.045))
    for k in range(3):
        start = k * 120 + 15
        end = start + 85
        d.arc([(cx - r) * s, (cy - r) * s, (cx + r) * s, (cy + r) * s], start, end, fill=WHITE, width=int(w * s))
        if size >= 32:
            a = math.radians(end)
            tx, ty = cx + r * math.cos(a), cy + r * math.sin(a)
            tang = a + math.pi / 2
            hl = w * 1.6
            p1 = (tx + hl * math.cos(tang), ty + hl * math.sin(tang))
            p2 = (tx + hl * 0.8 * math.cos(a), ty + hl * 0.8 * math.sin(a))
            p3 = (tx - hl * 0.8 * math.cos(a), ty - hl * 0.8 * math.sin(a))
            d.polygon([(p1[0] * s, p1[1] * s), (p2[0] * s, p2[1] * s), (p3[0] * s, p3[1] * s)], fill=WHITE)


def magnifier(d, size, s, simple):
    cx, cy = size * 0.70, size * 0.66
    R = size * (0.17 if simple else 0.15)
    o = max(1.0, size * 0.035)
    # handle towards the bottom right
    a = math.radians(45)
    hw = size * (0.09 if simple else 0.075)
    x0, y0 = cx + R * math.cos(a), cy + R * math.sin(a)
    x1, y1 = cx + (R + size * 0.18) * math.cos(a), cy + (R + size * 0.18) * math.sin(a)
    d.line([(x0 * s, y0 * s), (x1 * s, y1 * s)], fill=DARK, width=int((hw + 2 * o) * s))
    d.line([(x0 * s, y0 * s), (x1 * s, y1 * s)], fill=HANDLE, width=int(hw * s))
    d.ellipse([(cx - R - o) * s, (cy - R - o) * s, (cx + R + o) * s, (cy + R + o) * s], fill=DARK)
    ring = max(1.0, size * 0.04)
    d.ellipse([(cx - R) * s, (cy - R) * s, (cx + R) * s, (cy + R) * s], fill=(150, 160, 175, 255))
    d.ellipse([(cx - R + ring) * s, (cy - R + ring) * s, (cx + R - ring) * s, (cy + R - ring) * s], fill=GLASS)
    if not simple:
        d.arc([(cx - R * 0.6) * s, (cy - R * 0.6) * s, (cx + R * 0.6) * s, (cy + R * 0.6) * s], 200, 260,
              fill=WHITE, width=int(max(1, size * 0.02) * s))


def draw(size):
    s = SS
    img = Image.new("RGBA", (size * s, size * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    simple = size <= 24
    bin_body(d, size, s, simple)
    magnifier(d, size, s, simple)
    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    images = {n: draw(n) for n in sizes}
    images[256].save("RecycleBinBrowser.ico", sizes=[(n, n) for n in sizes],
                     append_images=[images[n] for n in sizes if n != 256])
    preview = Image.new("RGBA", (sum(sizes) + 10 * len(sizes) + 10, 276), (240, 240, 240, 255))
    x = 10
    for n in sizes:
        preview.paste(images[n], (x, 266 - n), images[n])
        x += n + 10
    preview.save("icon-preview.png")
