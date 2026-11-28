"""Draws FileNameNormalizer.ico (16 to 256 px; 16-24 px use a simplified drawing) and icon-preview.png into the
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


def normalizer(d, n, s, simple):
    """FileNameNormalizer: teal name tag with text lines and a yellow pencil (rename)."""
    t = max(1.0, n * 0.035)
    TEAL = (32, 150, 160, 255)
    x0, y0, x1, y1 = n * 0.04, n * 0.20, n * 0.86, n * 0.66
    pts = [(x0 + (y1 - y0) * 0.45, y0), (x1, y0), (x1, y1), (x0 + (y1 - y0) * 0.45, y1), (x0, (y0 + y1) / 2)]
    d.polygon(P(pts, s), fill=DARK)
    pi = [(pts[0][0] + t * 0.4, y0 + t), (x1 - t, y0 + t), (x1 - t, y1 - t), (pts[3][0] + t * 0.4, y1 - t), (x0 + t * 1.8, (y0 + y1) / 2)]
    d.polygon(P(pi, s), fill=TEAL)
    hr = n * 0.045
    hx = x0 + (y1 - y0) * 0.36
    d.ellipse([(hx - hr) * s, ((y0 + y1) / 2 - hr) * s, (hx + hr) * s, ((y0 + y1) / 2 + hr) * s], fill=DARK)
    lines = [0.36, 0.50] if not simple else [0.43]
    for i, f in enumerate(lines):
        yy = n * f
        d.rectangle([n * 0.36 * s, yy * s, n * (0.78 - 0.14 * i) * s, (yy + n * (0.05 if not simple else 0.07)) * s], fill=WHITE)
    # pencil from bottom-right going up-left
    L, W = n * 0.40, n * (0.13 if not simple else 0.16)
    tipx, tipy = n * 0.52, n * 0.60
    ux, uy = 0.7071, 0.7071
    px, py = -uy, ux
    def q(a, b):
        return (tipx + ux * a + px * b, tipy + uy * a + py * b)
    o = t
    d.polygon(P([q(-o * 1.2, 0), q(L * 0.22, -W / 2 - o), q(L + o, -W / 2 - o), q(L + o, W / 2 + o), q(L * 0.22, W / 2 + o)], s), fill=DARK)
    d.polygon(P([q(L * 0.22, -W / 2), q(L * 0.82, -W / 2), q(L * 0.82, W / 2), q(L * 0.22, W / 2)], s), fill=(250, 200, 50, 255))
    d.polygon(P([q(L * 0.84, -W / 2), q(L, -W / 2), q(L, W / 2), q(L * 0.84, W / 2)], s), fill=(240, 120, 140, 255))
    d.polygon(P([q(o * 0.6, 0), q(L * 0.20, -W / 2), q(L * 0.20, W / 2)], s), fill=(240, 215, 170, 255))
    d.polygon(P([q(0, 0), q(L * 0.08, -W * 0.2), q(L * 0.08, W * 0.2)], s), fill=DARK)


if __name__ == "__main__":
    build("FileNameNormalizer", normalizer)
