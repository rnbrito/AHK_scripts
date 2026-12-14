#!/usr/bin/env python3
# Punysher icon (approved layout, Rafael 2026-12-14).
# Source art: Punysher-source-art.png (Rafael's generated cop face, 2048 px, transparent).
# Layout: cop centered on top, yellow speech balloon at the bottom with its tail
# pointing up to the mouth, saying the Punycode-style "swear" text.
#   >= 48 px : balloon "xn--#@$%!" (rendered at 1024 and downscaled)
#   32-40 px : balloon "xn--!" drawn natively (crisp, readable)
#   16-24 px : same layout as 32 px, balloon shows pixel-drawn "x-!"
# Usage: python make_icon.py [outdir]  -> Punysher.ico + Punysher-icon-preview.png
import os, sys
from PIL import Image, ImageDraw, ImageFont

sHere = os.path.dirname(os.path.abspath(__file__))
sOutDir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(sHere)
oRef = Image.open(os.path.join(sHere, "Punysher-source-art.png")).convert("RGBA")
aFonts = ["DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
          "arialbd.ttf", r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\verdanab.ttf"]
YEL = (255, 214, 40, 255); OUT = (12, 12, 14, 255)
nMouthY = 1760 / 2048          # just below the lower lip, in source-art units

def foFont(iPx):
    for s in aFonts:
        try: return ImageFont.truetype(s, iPx)
        except OSError: pass
    return ImageFont.load_default()

def foFitFont(d, sText, iMaxW, iMaxH, iStart):
    for iPx in range(iStart, 3, -1):
        f = foFont(iPx); l, t, r, b = d.textbbox((0, 0), sText, font=f)
        if r - l <= iMaxW and b - t <= iMaxH: return f
    return foFont(4)

def foLarge(iSize):
    K = 4; S = 256 * K
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    cs = 200 * K; ox = (S - cs) // 2
    img.alpha_composite(oRef.resize((cs, cs), Image.LANCZOS), (ox, 0))
    mx = ox + cs // 2 - int(6 * K); my = int(cs * nMouthY)
    ow = 5 * K; bx0, by0, bx1, by1 = 3 * K, 188 * K, 253 * K, 253 * K
    tail = [(mx - 16 * K, by0 + ow), (mx + 16 * K, by0 + ow), (mx + 2 * K, my)]
    d.polygon(tail, fill=OUT)
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=22 * K, fill=YEL, outline=OUT, width=ow)
    d.polygon([(tail[0][0] + int(1.3 * ow), tail[0][1] + ow), (tail[1][0] - int(1.3 * ow), tail[1][1] + ow),
               (tail[2][0], tail[2][1] + int(2.6 * ow))], fill=YEL)
    sText = "xn--#@$%!"
    f = foFitFont(d, sText, bx1 - bx0 - 16 * K, by1 - by0 - 18 * K, 80 * K)
    d.text(((bx0 + bx1) // 2, (by0 + by1) // 2 + K), sText, font=f, fill=OUT, anchor="mm")
    return img.resize((iSize, iSize), Image.LANCZOS)

def fCutCorners(img, x0, y0, x1, y1):
    # rounded look at pixel scale: drop the 4 corner pixels of the plaque
    for p in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        img.putpixel(p, (0, 0, 0, 0))

def foMedium(z):           # 32-40 px: same proportions, "xn--!" drawn natively
    img = Image.new("RGBA", (z, z), (0, 0, 0, 0))
    cs = round(z * 200 / 256)
    img.alpha_composite(oRef.resize((cs, cs), Image.LANCZOS), ((z - cs) // 2, 0))
    d = ImageDraw.Draw(img); bh = round(z * 11 / 32); by0 = z - bh
    mx = z // 2; my = round(cs * nMouthY)
    d.polygon([(mx - 2, by0), (mx + 1, by0), (mx, my)], fill=OUT)
    d.rectangle([0, by0, z - 1, z - 1], fill=YEL, outline=OUT)
    fCutCorners(img, 0, by0, z - 1, z - 1)
    f = foFitFont(d, "xn--!", z - 3, bh - 2, bh + 3)
    d.text((z / 2, by0 + bh / 2), "xn--!", font=f, fill=OUT, anchor="mm")
    return img

def foSmall(z):            # 16-24 px: same layout as 32 px, balloon text = pixel "x-!"
    img = Image.new("RGBA", (z, z), (0, 0, 0, 0))
    cs = round(z * 200 / 256)
    img.alpha_composite(oRef.resize((cs, cs), Image.LANCZOS), ((z - cs) // 2, 0))
    d = ImageDraw.Draw(img); bh = round(z * 11 / 32); by0 = z - bh
    mx = z // 2; my = round(cs * nMouthY)
    d.polygon([(mx - 1, by0), (mx + 1, by0), (mx, my)], fill=OUT)
    d.rectangle([0, by0, z - 1, z - 1], fill=YEL, outline=OUT)
    fCutCorners(img, 0, by0, z - 1, z - 1)
    iTop = by0 + 1; iRows = bh - 2           # 6 rows at 24 px, 4 at 16 px
    g = 5 if iRows >= 6 else 3               # size of the "x"
    y0 = iTop + (iRows - g) // 2
    x = (z - (14 if g == 5 else 8)) // 2     # centre the 14 / 8 px wide "x-!"
    for i in range(g):                       # "x"
        d.point((x + i, y0 + i), fill=OUT); d.point((x + g - 1 - i, y0 + i), fill=OUT)
    x += g + (2 if g == 5 else 1)            # "-"
    yMid = y0 + g // 2
    d.line([(x, yMid), (x + (3 if g == 5 else 2) - 1, yMid)], fill=OUT)
    x += (3 if g == 5 else 2) + (2 if g == 5 else 1)
    d.line([(x, y0), (x, y0 + g - 3)], fill=OUT)   # "!" stem
    d.point((x, y0 + g - 1), fill=OUT)             # "!" dot
    if g == 5:                                     # 2 px wide at 24 px
        d.line([(x + 1, y0), (x + 1, y0 + g - 3)], fill=OUT); d.point((x + 1, y0 + g - 1), fill=OUT)
    return img

def foIcon(z):
    if z >= 48: return foLarge(z)
    if z >= 32: return foMedium(z)
    return foSmall(z)

if __name__ == "__main__":
    lSizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
    aImgs = {z: foIcon(z) for z in lSizes}
    aImgs[256].save(os.path.join(sOutDir, "Punysher.ico"), sizes=[(z, z) for z in lSizes],
                    append_images=[aImgs[z] for z in lSizes[:-1]])
    oPv = Image.new("RGBA", (256 + 16 + sum(z + 12 for z in (64, 48, 32, 24, 16)), 256), (240, 240, 240, 255))
    oPv.alpha_composite(aImgs[256], (0, 0)); x = 272
    for z in (64, 48, 32, 24, 16):
        oPv.alpha_composite(aImgs[z], (x, 128 - z // 2)); x += z + 12
    oPv.save(os.path.join(sOutDir, "Punysher-icon-preview.png"))
    print("wrote", sOutDir)
