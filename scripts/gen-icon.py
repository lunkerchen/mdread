#!/usr/bin/env python3
"""Draws the MDRead app icon and writes Sources/MDRead/Assets.xcassets/AppIcon.appiconset.
Re-run after tweaking colours. Needs Pillow."""
import json, math, pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageFont

root = pathlib.Path(__file__).resolve().parent.parent
out = root / "Sources/MDRead/Assets.xcassets/AppIcon.appiconset"
out.mkdir(parents=True, exist_ok=True)
(root / "Sources/MDRead/Assets.xcassets/Contents.json").write_text('{"info":{"author":"xcode","version":1}}')

S = 4            # supersample
N = 1024 * S
def px(v): return int(v * S)

def squircle_mask(size, inset, n=5.0):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    c = size / 2; r = size / 2 - inset
    pts = []
    for i in range(720):
        t = 2 * math.pi * i / 720
        ct, st = math.cos(t), math.sin(t)
        x = c + r * math.copysign(abs(ct) ** (2 / n), ct)
        y = c + r * math.copysign(abs(st) ** (2 / n), st)
        pts.append((x, y))
    d.polygon(pts, fill=255)
    return m

def vgrad(size, top, bot):
    g = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / (size - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return g.resize((size, size))

# --- body -------------------------------------------------------------
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
mask = squircle_mask(N, px(100))
body = vgrad(N, (126, 108, 250), (52, 40, 176)).convert("RGBA")
# soft top highlight: a smooth vertical alpha ramp (no hard-edged ellipse)
ramp = Image.new("L", (1, N))
for y in range(N):
    t = min(1.0, y / (N * 0.55))
    ramp.putpixel((0, y), int(52 * (1 - t) ** 2))
ramp = ramp.resize((N, N))
hl = Image.new("RGBA", (N, N), (255, 255, 255, 0))
hl.putalpha(ramp)
body = Image.alpha_composite(body, hl)
img.paste(body, (0, 0), mask)

# --- page -------------------------------------------------------------
pw, ph = 470, 590
x0, y0 = (1024 - pw) / 2, 175
page = Image.new("RGBA", (N, N), (0, 0, 0, 0))
pd = ImageDraw.Draw(page)
fold = 120
poly = [(x0, y0 + 40), (x0 + 40, y0), (x0 + pw - fold, y0), (x0 + pw, y0 + fold),
        (x0 + pw, y0 + ph - 40), (x0 + pw - 40, y0 + ph), (x0 + 40, y0 + ph), (x0, y0 + ph - 40)]
# rounded page via mask
pm = Image.new("L", (N, N), 0)
ImageDraw.Draw(pm).rounded_rectangle((px(x0), px(y0), px(x0 + pw), px(y0 + ph)), radius=px(44), fill=255)
ImageDraw.Draw(pm).polygon([(px(x0 + pw - fold), px(y0 - 2)), (px(x0 + pw + 2), px(y0 - 2)), (px(x0 + pw + 2), px(y0 + fold))], fill=0)
shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
shadow.paste((20, 10, 80, 150), (0, px(26)), pm)
img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(px(26))))
sheet = Image.new("RGBA", (N, N), (0, 0, 0, 0))
sheet.paste(vgrad(N, (255, 255, 255), (238, 236, 252)).convert("RGBA"), (0, 0), pm)
img = Image.alpha_composite(img, sheet)
d = ImageDraw.Draw(img)
# folded corner
d.polygon([(px(x0 + pw - fold), px(y0)), (px(x0 + pw - fold), px(y0 + fold - 30)),
           (px(x0 + pw - fold + 0), px(y0 + fold)), (px(x0 + pw), px(y0 + fold))], fill=(206, 200, 246, 255))
d.polygon([(px(x0 + pw - fold), px(y0)), (px(x0 + pw - fold), px(y0 + fold)), (px(x0 + pw), px(y0 + fold))], fill=(204, 198, 244, 255))

# --- content: heading + text lines -----------------------------------
ink = (86, 70, 220, 255); gray = (190, 188, 214, 255)
lx = x0 + 62
d.rounded_rectangle((px(lx), px(y0 + 78), px(lx + 190), px(y0 + 112)), radius=px(17), fill=ink)
for i, w in enumerate([300, 346, 270]):
    yy = y0 + 150 + i * 46
    d.rounded_rectangle((px(lx), px(yy), px(lx + w), px(yy + 20)), radius=px(10), fill=gray)

# --- markdown mark "M↓" in a badge ------------------------------------
bx0, by0, bx1, by1 = x0 + 62, y0 + 322, x0 + pw - 62, y0 + ph - 54
d.rounded_rectangle((px(bx0), px(by0), px(bx1), px(by1)), radius=px(30), fill=(86, 70, 220, 255))
font = ImageFont.truetype("/System/Library/Fonts/HelveticaNeue.ttc", px(130), index=1)  # Bold
d.text((px((bx0 + bx1) / 2 - 62), px((by0 + by1) / 2)), "M", font=font, fill=(255, 255, 255, 255), anchor="mm")
ax = (bx0 + bx1) / 2 + 72; ay = (by0 + by1) / 2
d.rounded_rectangle((px(ax - 11), px(ay - 50), px(ax + 11), px(ay + 14)), radius=px(11), fill=(255, 255, 255, 255))
d.polygon([(px(ax - 40), px(ay + 2)), (px(ax + 40), px(ay + 2)), (px(ax), px(ay + 52))], fill=(255, 255, 255, 255))

master = img.resize((1024, 1024), Image.LANCZOS)
master.save(root / "assets/icon-1024.png")

# --- asset catalog ----------------------------------------------------
images = []
for pt in (16, 32, 128, 256, 512):
    for sc in (1, 2):
        name = f"icon_{pt}x{pt}@{sc}x.png"
        master.resize((pt * sc, pt * sc), Image.LANCZOS).save(out / name)
        images.append({"idiom": "mac", "size": f"{pt}x{pt}", "scale": f"{sc}x", "filename": name})
(out / "Contents.json").write_text(json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2))
print("ok", len(images), "sizes")
