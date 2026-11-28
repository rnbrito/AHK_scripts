"""Draws SingleFilePageCreator.ico (16 to 256 px; 16-24 px use a simplified drawing) and icon-preview.png into the
current folder. Needs Pillow. Not needed to run the script."""
import math
from PIL import Image, ImageDraw

SS = 8
DARK = (34, 34, 38, 255)
WHITE = (255, 255, 255, 255)
PAPER = (250, 250, 250, 255)
GRAY = (150, 150, 158, 255)
GRAY_L = (205, 205, 212, 255)
FOLDER = (240, 190, 60, 255)
FOLDER_D = (205, 150, 30, 255)
GREEN = (46, 170, 90, 255)
GREEN_D = (24, 110, 56, 255)
BLUE = (52, 112, 220, 255)
BLUE_D = (30, 70, 160, 255)
RED = (220, 60, 60, 255)
ORANGE = (236, 120, 40, 255)

def P(pts, s):
    return [(x * s, y * s) for x, y in pts]

def rrect(d, box, r, fill, s, outline=None, t=0):
    x0, y0, x1, y1 = box
    if outline is not None and t > 0:
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=outline)
        d.rounded_rectangle([(x0 + t) * s, (y0 + t) * s, (x1 - t) * s, (y1 - t) * s], radius=max(0.3, r - t) * s, fill=fill)
    else:
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=fill)

def folder(d, size, s, box, simple, front=FOLDER, back=FOLDER_D):
    """Yellow folder: back with a tab, front panel."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    t = max(1.0, size * 0.035)
    tab = [x0, y0, x0 + w * 0.42, y0 + h * 0.3]
    rrect(d, tab, size * 0.04, back, s, DARK, t)
    rrect(d, [x0, y0 + h * 0.14, x1, y1], size * 0.05, back, s, DARK, t)
    rrect(d, [x0, y0 + h * 0.30, x1, y1], size * 0.05, front, s, DARK, t)

def page(d, size, s, box, fold=0.28, fill=PAPER):
    """Document page with a folded top-right corner."""
    x0, y0, x1, y1 = box
    t = max(1.0, size * 0.035)
    f = (x1 - x0) * fold
    outer = [(x0, y0), (x1 - f, y0), (x1, y0 + f), (x1, y1), (x0, y1)]
    d.polygon(P(outer, s), fill=DARK)
    inner = [(x0 + t, y0 + t), (x1 - f - t * 0.4, y0 + t), (x1 - t, y0 + f + t * 0.4), (x1 - t, y1 - t), (x0 + t, y1 - t)]
    d.polygon(P(inner, s), fill=fill)
    d.polygon(P([(x1 - f, y0), (x1 - f, y0 + f), (x1, y0 + f)], s), fill=DARK)
    d.polygon(P([(x1 - f + t, y0 + t * 2.2), (x1 - f + t, y0 + f - t), (x1 - t * 2.2, y0 + f - t)], s), fill=GRAY_L)

def disc(d, size, s, cx, cy, R, fill):
    o = max(1.0, size * 0.035)
    d.ellipse([(cx - R - o) * s, (cy - R - o) * s, (cx + R + o) * s, (cy + R + o) * s], fill=DARK)
    d.ellipse([(cx - R) * s, (cy - R) * s, (cx + R) * s, (cy + R) * s], fill=fill)

def line(d, pts, w, fill, s):
    d.line(P(pts, s), fill=fill, width=max(1, int(round(w * s))), joint="curve")
    r = w / 2
    for x, y in (pts[0], pts[-1]):
        d.ellipse([(x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s], fill=fill)

def arc_arrow(d, s, cx, cy, ra, start, end, w, fill, head_at_end=True, ccw=False):
    """Arc from start to end degrees (screen coordinates, clockwise), arrow head at one end."""
    d.arc([(cx - ra) * s, (cy - ra) * s, (cx + ra) * s, (cy + ra) * s], start, end, fill=fill, width=max(1, int(w * s)))
    ang = end if head_at_end else start
    a = math.radians(ang)
    tx, ty = cx + ra * math.cos(a), cy + ra * math.sin(a)
    sign = 1 if head_at_end else -1
    tang = a + sign * math.pi / 2
    hl = w * 1.8
    p1 = (tx + hl * math.cos(tang), ty + hl * math.sin(tang))
    p2 = (tx + hl * 0.95 * math.cos(a), ty + hl * 0.95 * math.sin(a))
    p3 = (tx - hl * 0.95 * math.cos(a), ty - hl * 0.95 * math.sin(a))
    d.polygon(P([p1, p2, p3], s), fill=fill)

def build(name, draw, preview="icon-preview.png"):
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    images = {}
    for n in sizes:
        img = Image.new("RGBA", (n * SS, n * SS), (0, 0, 0, 0))
        draw(ImageDraw.Draw(img), n, SS, n <= 24)
        images[n] = img.resize((n, n), Image.LANCZOS)
    images[256].save(name + ".ico", sizes=[(n, n) for n in sizes],
                     append_images=[images[n] for n in sizes if n != 256])
    pv = Image.new("RGBA", (sum(sizes) + 10 * len(sizes), 266), (255, 255, 255, 255))
    x = 5
    for n in sizes:
        pv.paste(images[n], (x, 5), images[n]); x += n + 10
    pv.save(preview)


def single(d, n, s, simple):
    """SingleFilePageCreator: two pages behind merging into one page with orange </>."""
    if not simple:
        page(d, n, s, [n * 0.06, n * 0.04, n * 0.50, n * 0.58], fill=GRAY_L)
        page(d, n, s, [n * 0.16, n * 0.12, n * 0.60, n * 0.66], fill=(228, 228, 234, 255))
    page(d, n, s, [n * 0.26, n * 0.22, n * 0.94, n * 0.96] if not simple else [n * 0.14, n * 0.04, n * 0.88, n * 0.96])
    cx = n * (0.60 if not simple else 0.51)
    cy = n * (0.64 if not simple else 0.56)
    w = n * (0.075 if not simple else 0.10)
    a = n * (0.11 if not simple else 0.15)
    line(d, [(cx - a * 0.9, cy - a), (cx - a * 1.9, cy), (cx - a * 0.9, cy + a)], w, ORANGE, s)
    line(d, [(cx + a * 0.9, cy - a), (cx + a * 1.9, cy), (cx + a * 0.9, cy + a)], w, ORANGE, s)
    line(d, [(cx + a * 0.35, cy - a * 1.1), (cx - a * 0.35, cy + a * 1.1)], w, BLUE, s)


if __name__ == "__main__":
    build("SingleFilePageCreator", single)
