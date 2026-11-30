"""Draws ExplorerFoldersSorting.ico (16 to 256 px; 16-24 px use a simplified drawing) and icon-preview.png into the
current folder. Needs Pillow. Not needed to run the script."""
from PIL import Image, ImageDraw

SS = 8
DARK = (34, 34, 38, 255)
FOLDER = (240, 190, 60, 255)
FOLDER_D = (205, 150, 30, 255)
PAPER = (250, 250, 250, 255)
BLUE = (52, 112, 220, 255)
GREEN = (46, 170, 90, 255)
PIN = (220, 60, 60, 255)


def P(pts, s):
    return [(x * s, y * s) for x, y in pts]


def rrect(d, box, r, fill, s, outline=None, t=0):
    x0, y0, x1, y1 = box
    if outline is not None and t > 0:
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=outline)
        d.rounded_rectangle([(x0 + t) * s, (y0 + t) * s, (x1 - t) * s, (y1 - t) * s], radius=max(0.3, r - t) * s, fill=fill)
    else:
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=fill)


def folder(d, n, s, box):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    t = max(1.0, n * 0.035)
    rrect(d, [x0, y0, x0 + w * 0.42, y0 + h * 0.3], n * 0.04, FOLDER_D, s, DARK, t)
    rrect(d, [x0, y0 + h * 0.14, x1, y1], n * 0.05, FOLDER_D, s, DARK, t)
    rrect(d, [x0, y0 + h * 0.30, x1, y1], n * 0.05, FOLDER, s, DARK, t)


def arrow(d, n, s, cx, y0, y1, w, fill, down):
    """Vertical arrow from y0 to y1 with the head at the bottom (down) or top."""
    t = max(1.0, n * 0.03)
    hw, hl = w * 1.9, w * 1.7
    if down:
        shaft = [cx - w / 2, y0, cx + w / 2, y1 - hl]
        head = [(cx - hw, y1 - hl), (cx + hw, y1 - hl), (cx, y1)]
    else:
        shaft = [cx - w / 2, y0 + hl, cx + w / 2, y1]
        head = [(cx - hw, y0 + hl), (cx + hw, y0 + hl), (cx, y0)]
    d.rectangle([(shaft[0] - t) * s, (shaft[1] - t) * s, (shaft[2] + t) * s, (shaft[3] + t) * s], fill=DARK)
    hx = [(x, y) for x, y in head]
    d.polygon(P([(hx[0][0] - t * 1.4, hx[0][1] - (t if down else -t) * 0.6), (hx[1][0] + t * 1.4, hx[1][1] - (t if down else -t) * 0.6),
                 (hx[2][0], hx[2][1] + (t if down else -t) * 1.6)], s), fill=DARK)
    d.rectangle([shaft[0] * s, shaft[1] * s, shaft[2] * s, shaft[3] * s], fill=fill)
    d.polygon(P(head, s), fill=fill)


def draw(d, n, s, simple):
    """Folder; a card with sorted bars; a blue down arrow (first level) and a green up arrow (second level)."""
    folder(d, n, s, [n * 0.03, n * 0.12, n * 0.80, n * 0.88])
    t = max(1.0, n * 0.035)
    x0, y0, x1, y1 = n * 0.14, n * 0.40, n * 0.64, n * 0.84
    rrect(d, [x0, y0, x1, y1], n * 0.04, PAPER, s, DARK, t)
    rows = 3 if simple else 4
    gh = (y1 - y0 - 2 * t) / rows
    for r in range(rows):
        yy = y0 + t + r * gh
        frac = 0.9 - r * (0.55 / rows)
        d.rectangle([(x0 + 2.2 * t) * s, (yy + gh * 0.3) * s, (x0 + 2.2 * t + (x1 - x0 - 4.4 * t) * frac) * s,
                     (yy + gh * 0.7) * s], fill=BLUE if r == 0 else (150, 150, 158, 255))
    if simple:
        arrow(d, n, s, n * 0.84, n * 0.10, n * 0.92, n * 0.13, BLUE, True)
    else:
        arrow(d, n, s, n * 0.72, n * 0.14, n * 0.94, n * 0.10, BLUE, True)
        arrow(d, n, s, n * 0.885, n * 0.30, n * 0.94, n * 0.055, GREEN, False)


def build(name, preview="icon-preview.png"):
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


if __name__ == "__main__":
    build("ExplorerFoldersSorting")
