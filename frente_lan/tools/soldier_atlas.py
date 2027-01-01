#!/usr/bin/env python3
"""Arma el atlas del soldado desde Microsoft Rocketbox (MIT), Military_Male_01.
Tapa bandera, nombres e insignias reales y genera un uniforme por equipo.
Uso: soldier_atlas.py <carpeta Textures> <salida>"""
import sys
import numpy as np
from PIL import Image
src, out = sys.argv[1:3]
L = {"body": (0, 0, 1024, 1024), "head": (1024, 0, 512, 512), "helmet": (1536, 0, 512, 512), "equipment": (1024, 512, 1024, 512)}
K = 2048 / 900
def load(n, k):
    f = f"{src}/sm002_{n}_{k}" + ("_acu" if k == "color" and n != "head" else "") + ".tga"
    return Image.open(f).convert("RGB")
def patch(im, dst, frm):
    """Copia un retazo de tela con bordes difuminados sobre una insignia."""
    from PIL import ImageFilter
    x0, y0, x1, y1 = [int(v * K) for v in dst]
    fx, fy = int(frm[0] * K), int(frm[1] * K)
    piece = im.crop((fx, fy, fx + x1 - x0, fy + y1 - y0))
    m = Image.new("L", piece.size, 0); m.paste(255, (10, 10, piece.size[0] - 10, piece.size[1] - 10))
    im.paste(piece, (x0, y0), m.filter(ImageFilter.GaussianBlur(5)))
PATCH = {"body": [((116, 472, 190, 572), (62, 590)), ((714, 470, 790, 578), (680, 590)), ((420, 314, 466, 342), (420, 262)), ((496, 830, 528, 862), (452, 680)), ((416, 510, 438, 580), (380, 510))],
         "helmet": [((545, 490, 604, 534), (430, 405))]}
atlas = {k: Image.new("RGB", (2048, 1024)) for k in ("color", "normal")}
for n, (x, y, w, h) in L.items():
    for k in atlas:
        im = load(n, k)
        for d, f in PATCH.get(n, []):
            patch(im, d, f)
        atlas[k].paste(im.resize((w, h), Image.LANCZOS), (x, y))
atlas["normal"].save(out + "/normal.png")
base = np.asarray(atlas["color"]).astype(float) / 255
lum = base.mean(-1, keepdims=True)
sat = base.max(-1, keepdims=True) - base.min(-1, keepdims=True)
cloth = np.zeros_like(lum)
cloth[:, :1024] = 1; cloth[:330, 1536:] = 1; cloth[512:, 1024:] = 1
warm = np.clip((base[..., :1] - base[..., 2:3] - 0.10) / 0.06, 0, 1) # botas y cuero conservan color
for name, tint, band in (("azul", (0.50, 0.58, 0.46), (0.10, 0.38, 0.95)), ("naranja", (1.12, 0.90, 0.62), (1.0, 0.42, 0.04))):
    c = base * (1 - cloth) + cloth * (warm * base * 0.8 + (1 - warm) * np.clip(lum * np.array(tint) * 1.05 + (base - lum) * 0.3, 0, 1))
    for xr in ((6, 262), (742, 1018)): # brazalete en ambas mangas
        y0, y1 = int(600 * 1024 / 900), int(630 * 1024 / 900)
        r = c[y0:y1, xr[0]:xr[1]]
        c[y0:y1, xr[0]:xr[1]] = np.clip(np.array(band) * (0.35 + lum[y0:y1, xr[0]:xr[1]] * 1.3), 0, 1)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")).save(f"{out}/{name}.jpg", quality=92)
