"""Draws ArchiveRepacker.ico (16 to 256 px) and preview.png into the current folder: an archive box
with a zipper and a green "recompress" circular arrow. 16-24 px use a simplified drawing. Needs Pillow.
Not needed to run the script."""
import math
from PIL import Image, ImageDraw

SS = 8
DARK = (34, 34, 38, 255)
BOX = (226, 160, 62, 255)        # cardboard amber
BOX_D = (186, 120, 34, 255)      # lid / shade
ZIP = (70, 70, 78, 255)
ZIP_L = (235, 235, 240, 255)
GREEN = (46, 170, 90, 255)
GREEN_D = (24, 110, 56, 255)
WHITE = (255, 255, 255, 255)

def box(d, size, s, simple):
    x0, x1 = size * 0.08, size * 0.74
    y0, y1 = size * 0.10, size * 0.80
    t = max(1.0, size * 0.04)
    r = size * 0.07
    d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=DARK)
    d.rounded_rectangle([(x0 + t) * s, (y0 + t) * s, (x1 - t) * s, (y1 - t) * s], radius=max(0.5, r - t) * s, fill=BOX)
    # lid band
    ly = y0 + (y1 - y0) * 0.26
    d.rectangle([(x0 + t) * s, (ly - t * 0.5) * s, (x1 - t) * s, (ly + t * 0.5) * s], fill=DARK)
    d.rectangle([(x0 + t) * s, (y0 + t + r * 0.4) * s, (x1 - t) * s, (ly - t * 0.5) * s], fill=BOX_D)
    # zipper down the middle
    cx = (x0 + x1) / 2
    zw = size * (0.10 if simple else 0.075)
    d.rectangle([(cx - zw / 2) * s, (y0 + t) * s, (cx + zw / 2) * s, (y1 - t) * s], fill=ZIP)
    if not simple:
        n = 9
        step = (y1 - y0 - 2 * t) / n
        for i in range(n):
            yy = y0 + t + step * (i + 0.5)
            side = -1 if i % 2 == 0 else 1
            d.rectangle([(cx + side * zw * 0.05 - zw * 0.32 + (zw * 0.3 if side > 0 else 0)) * s, (yy - step * 0.18) * s,
                         (cx + side * zw * 0.05 + (zw * 0.32 if side > 0 else 0) - (0 if side > 0 else 0)) * s, (yy + step * 0.18) * s], fill=ZIP_L)
    # zipper pull
    py = ly + size * 0.06
    pw, ph = size * 0.085, size * 0.13
    d.rounded_rectangle([(cx - pw / 2) * s, py * s, (cx + pw / 2) * s, (py + ph) * s], radius=pw * 0.35 * s, fill=DARK)
    d.rounded_rectangle([(cx - pw / 2 + t * 0.6) * s, (py + t * 0.6) * s, (cx + pw / 2 - t * 0.6) * s, (py + ph - t * 0.6) * s],
                        radius=pw * 0.25 * s, fill=ZIP_L)

def arrows(d, size, s):
    """Green disc with two white circular arrows (recompress) at the bottom right."""
    cx, cy, R = size * 0.685, size * 0.685, size * 0.275
    o = max(1.0, size * 0.035)
    d.ellipse([(cx - R - o) * s, (cy - R - o) * s, (cx + R + o) * s, (cy + R + o) * s], fill=DARK)
    d.ellipse([(cx - R) * s, (cy - R) * s, (cx + R) * s, (cy + R) * s], fill=GREEN)
    ra = R * 0.58
    w = max(1.5, size * 0.07)
    for start in (200, 20):
        end = start + 125
        d.arc([(cx - ra) * s, (cy - ra) * s, (cx + ra) * s, (cy + ra) * s], start, end, fill=WHITE, width=int(w * s))
        a = math.radians(end)
        tx, ty = cx + ra * math.cos(a), cy + ra * math.sin(a)
        # arrow head tangent to the circle (clockwise in screen coordinates)
        tang = a + math.pi / 2
        hl = w * 1.7
        p1 = (tx + hl * math.cos(tang), ty + hl * math.sin(tang))
        p2 = (tx + hl * 0.9 * math.cos(a), ty + hl * 0.9 * math.sin(a))
        p3 = (tx - hl * 0.9 * math.cos(a), ty - hl * 0.9 * math.sin(a))
        d.polygon([(p1[0] * s, p1[1] * s), (p2[0] * s, p2[1] * s), (p3[0] * s, p3[1] * s)], fill=WHITE)

def draw(size):
    s = SS
    img = Image.new("RGBA", (size * s, size * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    simple = size <= 24
    box(d, size, s, simple)
    arrows(d, size, s)
    return img.resize((size, size), Image.LANCZOS)

if __name__ == "__main__":
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    images = {n: draw(n) for n in sizes}
    images[256].save("ArchiveRepacker.ico", sizes=[(n, n) for n in sizes],
                     append_images=[images[n] for n in sizes if n != 256])
    preview = Image.new("RGBA", (sum(sizes) + 10 * len(sizes), 266), (255, 255, 255, 255))
    x = 5
    for n in sizes:
        preview.paste(images[n], (x, 5), images[n]); x += n + 10
    preview.save("preview.png")
