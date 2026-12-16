#!/usr/bin/env python3
# MboxBrowser icon: a stack of envelopes (the mbox) with a small folder-tree badge.
# Usage: python make_icon.py [outdir] -> MboxBrowser.ico + MboxBrowser-icon-preview.png
import os, sys
from PIL import Image, ImageDraw

sHere = os.path.dirname(os.path.abspath(__file__))
sOutDir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(sHere)
BLUE = (31, 111, 178, 255); DARK = (18, 60, 105, 255); PAPER = (250, 250, 247, 255)
RED = (214, 69, 65, 255); GREEN = (46, 150, 90, 255)

def fEnvelope(d, x0, y0, x1, y1, w, fill=PAPER):
    d.rounded_rectangle([x0, y0, x1, y1], radius=max(1, (y1 - y0) // 10), fill=fill, outline=DARK, width=w)
    mx = (x0 + x1) / 2; my = y0 + (y1 - y0) * 0.55
    d.line([(x0 + w, y0 + w), (mx, my), (x1 - w, y0 + w)], fill=DARK, width=w, joint="curve")

def foDraw(iSize):
    K = 4; S = 256 * K
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    w = 10 * K
    # back envelopes (the stack)
    fEnvelope(d, 64 * K, 22 * K, 244 * K, 132 * K, w, (220, 232, 245, 255))
    fEnvelope(d, 40 * K, 52 * K, 220 * K, 162 * K, w, (235, 242, 250, 255))
    # front envelope
    fEnvelope(d, 12 * K, 86 * K, 204 * K, 206 * K, w)
    # tree badge (blue disc, three branches)
    cx, cy, r = 198 * K, 196 * K, 56 * K
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=BLUE, outline=(255, 255, 255, 255), width=8 * K)
    lw = 9 * K; x = cx - 24 * K
    d.line([(x, cy - 26 * K), (x, cy + 24 * K)], fill=PAPER, width=lw)
    for dy in (-26, 0, 24):
        y = cy + dy * K
        d.line([(x, y), (cx + 26 * K, y)], fill=PAPER, width=lw)
    img = img.resize((iSize, iSize), Image.LANCZOS)
    return img

aSizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
aImages = [foDraw(i) for i in aSizes]
aImages[-1].save(os.path.join(sOutDir, "MboxBrowser.ico"), sizes=[(i, i) for i in aSizes], append_images=aImages[:-1])
oPreview = Image.new("RGBA", (sum(aSizes) + 10 * len(aSizes), 266), (255, 255, 255, 255)); x = 5
for oImg in aImages:
    oPreview.alpha_composite(oImg, (x, 266 - oImg.size[1] - 5)); x += oImg.size[0] + 10
oPreview.save(os.path.join(sOutDir, "MboxBrowser-icon-preview.png"))
