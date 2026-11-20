"""Draws MouseReconnectionIndicator.ico (16 to 256 px; 16-24 px use two arcs instead of the dotted ring)
and preview.png into the current folder. Needs Pillow. Not needed to run the script."""
import math
from PIL import Image, ImageDraw

BLUE = (59, 111, 224, 255)      # deep royal blue
BLUE_L = (111, 160, 255, 255)   # light royal blue (indicator colour)
RED = (232, 64, 64, 255)
DARK = (30, 30, 30, 255)
BODY = (250, 250, 250, 255)
SS = 8

def mouse(d, cx, cy, w, h, stroke, s, wheel=True):
    """Mouse body: rounded capsule with a split line and a wheel."""
    x0, y0, x1, y1 = cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
    r = w / 2
    d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=DARK)
    t = stroke
    d.rounded_rectangle([(x0 + t) * s, (y0 + t) * s, (x1 - t) * s, (y1 - t) * s], radius=(r - t) * s, fill=BODY)
    # buttons split line, from the top to about 40% of the height
    lw = max(1, t * 0.8)
    d.rectangle([(cx - lw / 2) * s, (y0 + t) * s, (cx + lw / 2) * s, (y0 + h * 0.42) * s], fill=DARK)
    d.rectangle([(x0 + t) * s, (y0 + h * 0.42 - lw / 2) * s, (x1 - t) * s, (y0 + h * 0.42 + lw / 2) * s], fill=DARK)
    if not wheel:
        return
    # wheel
    ww, wh = w * 0.18, h * 0.16
    d.rounded_rectangle([(cx - ww) * s, (y0 + h * 0.14) * s, (cx + ww) * s, (y0 + h * 0.14 + wh) * s],
                        radius=ww * s, fill=BLUE)

def big(size):
    s = SS
    img = Image.new("RGBA", (size * s, size * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    R = size * 0.41
    n = 12
    dot = size * 0.052
    for i in range(n):
        if i == 2:
            continue                       # the orbiting dot takes this place
        a = -math.pi / 2 + i * 2 * math.pi / n
        x, y = c + R * math.cos(a), c + R * math.sin(a)
        col = BLUE_L if i % 2 == 0 else RED
        e = dot + size * 0.012
        d.ellipse([(x - e) * s, (y - e) * s, (x + e) * s, (y + e) * s], fill=DARK)
        d.ellipse([(x - dot) * s, (y - dot) * s, (x + dot) * s, (y + dot) * s], fill=col)
    # orbiting head dot
    a = -math.pi / 2 + 2 * 2 * math.pi / n
    x, y = c + R * math.cos(a), c + R * math.sin(a)
    hd = size * 0.085
    d.ellipse([(x - hd - size * .015) * s, (y - hd - size * .015) * s, (x + hd + size * .015) * s, (y + hd + size * .015) * s], fill=DARK)
    d.ellipse([(x - hd) * s, (y - hd) * s, (x + hd) * s, (y + hd) * s], fill=BLUE)
    mouse(d, c, c + size * 0.01, size * 0.38, size * 0.54, max(1.0, size * 0.045), s)
    return img.resize((size, size), Image.LANCZOS)

def small(size):
    """16-24 px: mouse plus two thick arcs (blue and red) instead of the dotted ring."""
    s = SS
    img = Image.new("RGBA", (size * s, size * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = size / 2
    R = size * 0.44
    wdt = size * 0.13
    box = [(c - R) * s, (c - R) * s, (c + R) * s, (c + R) * s]
    d.arc(box, start=-80, end=10, fill=BLUE_L, width=round(wdt * s))
    d.arc(box, start=100, end=190, fill=RED, width=round(wdt * s))
    mouse(d, c, c, size * 0.46, size * 0.68, 1.0, s, wheel=size > 16)
    return img.resize((size, size), Image.LANCZOS)

sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
imgs = [small(z) if z <= 24 else big(z) for z in sizes]
imgs[-1].save("MouseReconnectionIndicator.ico", sizes=[(z, z) for z in sizes], append_images=imgs[:-1])
# preview: each size at its real size on light and dark, plus 8x zoom of 16 and 32
W = sum(sizes) + 10 * (len(sizes) + 1)
prev = Image.new("RGBA", (W, 2 * 256 + 30 + 8 * 32 + 20), (255, 255, 255, 255))
x = 10
for z, im in zip(sizes, imgs):
    prev.alpha_composite(im, (x, 10))
    dark = Image.new("RGBA", (z, z), (32, 32, 32, 255)); dark.alpha_composite(im)
    prev.paste(dark, (x, 276))
    x += z + 10
for i, (z, im) in enumerate([(16, imgs[0]), (32, imgs[3])]):
    zoom = im.resize((z * (8 if z == 16 else 4),) * 2, Image.NEAREST)
    bg = Image.new("RGBA", zoom.size, (200, 200, 200, 255)); bg.alpha_composite(zoom)
    prev.paste(bg, (10 + i * 160, 2 * 256 + 30))
prev.save("preview.png")
