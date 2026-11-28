"""Draws CCleanerConverter.ico (16 to 256 px; 16-24 px use a simplified drawing) and icon-preview.png into the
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



def ccleaner(d, n, s, simple):
    """CCleanerConverter: a broom (cleaning settings) with a green convert arrow."""
    t = max(1.0, n * 0.035)
    # handle: diagonal from top-right to the bristles
    hw = n * (0.09 if simple else 0.075)
    line(d, [(n * 0.80, n * 0.05), (n * 0.47, n * 0.43)], hw + 2 * t, DARK, s)
    line(d, [(n * 0.80, n * 0.05), (n * 0.47, n * 0.43)], hw, (160, 100, 50, 255), s)
    # bristles: trapezoid rotated with the handle
    ux, uy = -0.555, 0.832          # handle direction (down-left)
    px, py = uy, -ux                 # perpendicular
    cx, cy = n * 0.45, n * 0.44
    def q(a, b):
        return (cx + ux * a + px * b, cy + uy * a + py * b)
    L, w0, w1 = n * 0.32, n * 0.12, n * 0.24
    d.polygon(P([q(-t, -w0 - t), q(-t, w0 + t), q(L + t, w1 + t), q(L + t, -w1 - t)], s), fill=DARK)
    d.polygon(P([q(0, -w0), q(0, w0), q(L, w1), q(L, -w1)], s), fill=(245, 200, 60, 255))
    d.polygon(P([q(0, -w0), q(0, w0), q(L * 0.22, w0 + (w1 - w0) * 0.22), q(L * 0.22, -w0 - (w1 - w0) * 0.22)], s), fill=RED)
    if not simple:
        for b in (-0.5, 0, 0.5):
            line(d, [q(L * 0.35, b * w1 * 0.8), q(L * 0.95, b * w1 * 1.1)], max(1.0, n * 0.018), (200, 150, 30, 255), s)
    # green convert arrow at the bottom right
    cx2, cy2, R = n * 0.72, n * 0.72, n * 0.25
    disc(d, n, s, cx2, cy2, R, GREEN)
    w = max(1.5, n * 0.08)
    line(d, [(cx2 - R * 0.5, cy2), (cx2 + R * 0.2, cy2)], w, WHITE, s)
    a = R * 0.42
    d.polygon(P([(cx2 + R * 0.58, cy2), (cx2 + R * 0.1, cy2 - a), (cx2 + R * 0.1, cy2 + a)], s), fill=WHITE)

if __name__ == "__main__":
    build("CCleanerConverter", ccleaner)
