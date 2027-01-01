#!/usr/bin/env python3
"""Prepara los materiales de Poly Haven (CC0). Uso: textures.py <carpeta bajada con polyhaven_get.py> <salida>"""
import sys, numpy as np
from PIL import Image
src, out = sys.argv[1:3]
# nombre: (origen, gris?, brillo medio buscado, tamaño)
M = {"sand": ("gravelly_sand", 0, .47, 1024), "asphalt": ("asphalt_02", 0, .25, 1024), "dock": ("asphalt_04", 0, .33, 1024), "concrete": ("concrete_floor_worn_001", 0, .5, 1024),
     "plaster": ("painted_plaster_wall", 0, .66, 1024), "adobe": ("clay_plaster", 0, .50, 1024), "brick": ("red_brick_03", 0, None, 1024), "paint": ("rusty_painted_metal", 1, .62, 1024),
     "plate": ("blue_metal_plate", 1, .6, 1024), "burlap": ("hessian_230", 0, .46, 512), "planks": ("weathered_brown_planks", 0, None, 1024), "rock": ("rock_boulder_dry", 0, None, 1024),
     "bark": ("palm_tree_bark", 0, None, 512), "sheet": ("corrugated_iron_02", 1, .55, 1024)}
for k, (a, gray, mean, n) in M.items():
    d = np.asarray(Image.open(f"{src}/{a}_d.jpg").convert("RGB").resize((n, n), Image.LANCZOS)).astype(float) / 255
    if gray:
        y = d.max(-1) if k == "paint" else d.mean(-1); y = y * .55 + np.median(y) * .45 if k == "paint" else y; d = np.repeat(y[..., None], 3, -1) # óxido más suave
    if mean: d = np.clip(d * (mean / d.mean()), 0, 1)
    if k in ("adobe", "sand"): d = np.clip(d.mean(-1, keepdims=True) + (d - d.mean(-1, keepdims=True)) * .72, 0, 1) # menos saturado
    Image.fromarray((d * 255).astype("uint8")).save(f"{out}/{k}_d.jpg", quality=90)
    Image.open(f"{src}/{a}_n.jpg").convert("RGB").resize((n, n), Image.LANCZOS).save(f"{out}/{k}_n.jpg", quality=92)
    Image.open(f"{src}/{a}_a.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{out}/{k}_o.jpg", quality=90)

def read_hdr(p):
    f = open(p, "rb")
    while f.readline().strip(): pass
    _, h, _, w = f.readline().split(); h, w = int(h), int(w); b = f.read(); i = 0; im = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        i += 4
        for c in range(4):
            x = 0
            while x < w:
                n = b[i]; i += 1
                if n > 128: im[y, x:x + n - 128, c] = b[i]; i += 1; x += n - 128
                else: im[y, x:x + n, c] = np.frombuffer(b, np.uint8, n, i); i += n; x += n
    return im[..., :3] * np.exp2(im[..., 3:].astype(float) - 136)
def write_hdr(p, a):
    m = a.max(-1); e = np.where(m > 1e-9, np.floor(np.log2(np.maximum(m, 1e-9))) + 1, 0); o = np.zeros(a.shape[:2] + (4,), np.uint8)
    o[..., :3] = np.clip(a / np.exp2(e)[..., None] * 256, 0, 255); o[..., 3] = e + 128
    with open(p, "wb") as f: f.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % a.shape[:2] + o.tobytes())
for k, a in {"cielo_medanal": "kloofendal_48d_partly_cloudy_puresky", "cielo_puerto": "belfast_sunset_puresky"}.items():
    im = read_hdr(f"{src}/{a}.hdr"); h, w = im.shape[:2]; l = im.mean(-1); y, x = np.unravel_index(l.argmax(), l.shape)
    hz = im[int(h * .46):int(h * .495)].mean((0, 1)); print(k, "sol: elevación %.1f° u=%.4f" % (90 - (y + .5) / h * 180, (x + .5) / w), "máx %.0f" % l.max(), "horizonte", hz.round(3), "media", im[: h // 2].mean((0, 1)).round(3))
    write_hdr(f"{out}/{k}.hdr", im / (1 + im / 7)) # el sol lo pone la luz direccional
