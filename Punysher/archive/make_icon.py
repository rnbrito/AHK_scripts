#!/usr/bin/env python3
# Punysher icon (approved layout, Rafael 2026-12-14).
# Source art: Punysher-source-art.png (Rafael's generated cop face, 2048 px, transparent).
# Layout: cop centered on top, yellow speech balloon at the bottom with its tail
# pointing up to the mouth, saying the Punycode-style "swear" text.
#   >= 48 px : balloon "xn--#@$%!" (rendered at 1024 and downscaled)
#   32-40 px : balloon "xn--!" drawn natively (crisp, readable)
#   16-24 px : small plaque with pixel "x-!", so the face stays recognizable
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

def foMedium(z):           # 32-40 px: same proportions, "xn--!" drawn natively
    img = Image.new("RGBA", (z, z), (0, 0, 0, 0))
    cs = round(z * 200 / 256)
    img.alpha_composite(oRef.resize((cs, cs), Image.LANCZOS), ((z - cs) // 2, 0))
    d = ImageDraw.Draw(img); bh = round(z * 11 / 32); by0 = z - bh
    mx = z // 2; my = round(cs * nMouthY)
    d.polygon([(mx - 2, by0), (mx + 1, by0), (mx, my)], fill=OUT)
    d.rounded_rectangle([0, by0, z - 1, z - 1], radius=2, fill=YEL, outline=OUT)
    f = foFitFont(d, "xn--!", z - 3, bh - 2, bh + 3)
    d.text((z / 2, by0 + bh / 2), "xn--!", font=f, fill=OUT, anchor="mm")
    return img

def foSmall(z):            # 16-24 px: face first, small plaque with pixel "x-!" as a hint
    img = Image.new("RGBA", (z, z), (0, 0, 0, 0))
    cs = round(z * 0.90)
    img.alpha_composite(oRef.resize((cs, cs), Image.LANCZOS), ((z - cs) // 2, 0))
    d = ImageDraw.Draw(img)
    bh = 6 if z >= 20 else 5                # no black border: glyphs need every pixel
    bw = 13 if z >= 20 else 11
    bx0 = (z - bw) // 2; by0 = z - bh
    d.rectangle([bx0, by0, bx0 + bw - 1, z - 1], fill=YEL)
    iTop = by0 + 1; iRows = bh - 2          # 4 rows (20-24 px) or 3 rows (16 px)
    yx = iTop + iRows - 3                   # "x" sits on the baseline, 3x3
    x = bx0 + (2 if z >= 20 else 1)
    for i in range(3):
        d.point((x + i, yx + i), fill=OUT); d.point((x + 2 - i, yx + i), fill=OUT)
    x += 4                                  # "-" (2 px wide, middle of the x)
    d.line([(x, yx + 1), (x + 1, yx + 1)], fill=OUT)
    x += (4 if z >= 20 else 3)              # "!": stem + dot (no gap at 16 px)
    if iRows >= 4:
        d.line([(x, iTop), (x, iTop + 1)], fill=OUT); d.point((x, iTop + 3), fill=OUT)
    else:
        d.point((x, iTop), fill=OUT); d.point((x, iTop + 2), fill=OUT)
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
