#!/usr/bin/env python3
"""Sintetiza todos los sonidos del juego (contenido propio). Uso: sounds.py <salida>"""
import sys, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 32000
rng = np.random.default_rng(5)
def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.standard_normal(int(d * SR))
def filt(x, lo=None, hi=None):
    if lo and hi: s = butter(2, [lo, hi], "band", fs=SR, output="sos")
    elif hi: s = butter(2, hi, "low", fs=SR, output="sos")
    else: s = butter(2, lo, "high", fs=SR, output="sos")
    return sosfilt(s, x)
def space(x, d, hi, wet):
    """Eco exterior: reflexiones sueltas y cola oscura."""
    t = T(d); ir = filt(noise(d), None, hi) * np.exp(-t * 5.5 / d); ir /= np.sqrt((ir ** 2).sum())
    for ms, g in ((70, .9), (118, .6), (190, .45), (260, .3)):
        i = int(ms * SR / 1000)
        if i < len(ir): ir[i] += g * .6
    y = fftconvolve(np.pad(x, (0, len(ir))), ir)[: len(x) + len(ir)]
    out = np.pad(x, (0, len(ir))).astype(float); out += wet * y * np.abs(x).max() / (np.abs(y).max() + 1e-9); return out
def save(n, x, peak=.95, drive=1.6):
    x = x / (np.abs(x).max() + 1e-9); x = np.tanh(x * drive) / np.tanh(drive); k = min(200, len(x)); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f"{sys.argv[1]}/{n}.wav", "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", "")); w.writeframes((x * peak * 32767).astype("<i2").tobytes())
def shot(n, crack, body, thump, dur, tail, wet, hi=6000):
    t = T(dur)
    x = crack * filt(noise(dur), 2200) * np.exp(-t * 260) * 1.8          # chasquido
    x += body * filt(noise(dur), 180, hi) * np.exp(-t * 34) * 1.3          # gases
    x += thump * np.sin(2 * np.pi * np.cumsum(48 + 130 * np.exp(-t * 38)) / SR) * np.exp(-t * 20)
    mech = filt(noise(dur), 1500, 5000) * np.exp(-((t - .055) * 150) ** 2) * .16 # mecanismo
    save(n, space(x + mech, tail, 2400, wet), drive=2.4)
shot("rifle", 1, .9, .9, .25, 1.0, .5); shot("smg", .7, .9, .55, .2, .6, .38, 5000); shot("lmg", 1, 1, 1.1, .25, 1.0, .5)
shot("shotgun", .7, 1.3, 1.5, .4, 1.3, .55, 3800); shot("sniper", 1.5, 1.1, 1.5, .4, 2.0, .7); shot("pistol", .9, .9, .5, .2, .7, .4, 5200)
shot("mg", 1, 1.1, 1.7, .3, 1.2, .5, 4200); shot("cannon", .8, 1.3, 2.6, .7, 2.2, .7, 2500); shot("thunder", .9, 1.6, 2.2, .5, 1.7, .6, 3200)
t = T(1.1); x = filt(noise(1.1), 300, 3500) * np.minimum(1, t * 40) * np.exp(-t * 3.2); save("rocket", space(x + .8 * filt(noise(1.1), None, 160) * 6 * np.exp(-t * 9), .6, 1500, .3)); save("pod", x[: int(.6 * SR)])
t = T(2.4); x = filt(noise(2.4), None, 1100) * np.exp(-t * 4.2) * 2 + filt(noise(2.4), 1500) * np.exp(-t * 60) * 1.2 + np.sin(2 * np.pi * np.cumsum(30 + 70 * np.exp(-t * 9)) / SR) * np.exp(-t * 4) * 1.8
x += filt(noise(2.4), 800, 4000) * (rng.random(len(t)) > .996) * np.exp(-t * 1.5) * 5; save("boom", space(x, 1.6, 700, .5), drive=3)
t = T(.16); save("crack", filt(noise(.16), 2500) * np.exp(-t * 90) + .5 * filt(noise(.16), 900, 2500) * np.exp(-t * 35))
t = T(.14); save("hit_dirt", filt(noise(.14), 200, 1800) * np.exp(-t * 45), .6); t = T(.35); save("hit_metal", sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, d in ((2130, 16), (3370, 22), (5210, 30), (1210, 14))) + filt(noise(.35), 2000) * np.exp(-t * 120) * 3, .5)
t = T(.12); save("hit_body", filt(noise(.12), 80, 700) * np.exp(-t * 50), .8)
def clicks(d, at):
    x = np.zeros(int(d * SR)); t = T(.07)
    for a, f in at:
        c = filt(noise(.07), f * .6, f * 1.6) * np.exp(-t * 110); i = int(a * SR); x[i:i + len(c)] += c
    return x
save("reload", clicks(1.7, ((.08, 1500), (.14, 900), (.85, 1100), (.92, 2300), (1.38, 1900), (1.47, 2700))), .55); save("empty", clicks(.1, ((.005, 2600),)), .4); save("step", filt(noise(.16), 90, 900) * np.exp(-T(.16) * 32), .35)
save("casing", clicks(.5, ((.0, 5200), (.13, 6100), (.21, 5600))), .3)
t = T(.35); save("plasma", np.sin(2 * np.pi * np.cumsum(260 + 1500 * np.exp(-t * 16)) / SR) * np.exp(-t * 11) + .4 * filt(noise(.35), 1500, 6000) * np.exp(-t * 30), .8)
t = T(1.9); save("sun", space((np.sin(2 * np.pi * np.cumsum(70 + 420 * (t / 1.9) ** 2 + 30 * np.sin(2 * np.pi * 23 * t)) / SR) * np.minimum(1, t) + .5 * filt(noise(1.9), None, 300) * 4 * t) * np.where(t > 1.75, (1.9 - t) / .15, 1), .8, 1500, .3))
t = T(.18); save("tesla", sum(np.sign(np.sin(2 * np.pi * f * t + 6 * np.sin(2 * np.pi * 47 * t))) for f in (120, 183)) * .4 + filt(noise(.18), 3000) * (rng.random(len(t)) > .7), .6)
t = T(.9); save("rail", space(filt(noise(.9), 1500) * np.exp(-t * 30) * 1.5 + np.sin(2 * np.pi * np.cumsum(3200 * np.exp(-t * 6) + 90) / SR) * np.exp(-t * 6), 1.0, 3000, .4))
t = T(2.6); save("hole", (np.sin(2 * np.pi * np.cumsum(38 + 50 * (t / 2.6) ** 3 + 6 * np.sin(2 * np.pi * 5 * t)) / SR) + .6 * filt(noise(2.6), 200, 200 + 900) * (t / 2.6)) * np.minimum(1, t * 4))
t = T(.62); f = np.interp(t, [0, .06, .1, .16, .2, .26, .3, .46, .62], [480, 620, 470, 640, 480, 660, 620, 1150, 720]); env = np.interp(t, [0, .02, .08, .1, .12, .18, .2, .22, .28, .3, .34, .5, .62], [0, 1, .5, 0, 1, .4, 0, 1, .3, .05, 1, .9, 0])
ph = 2 * np.pi * np.cumsum(f * (1 + .03 * np.sin(2 * np.pi * 32 * t))) / SR; save("chicken", sum(np.sin(ph * k) / k ** .8 for k in range(1, 7)) * env, .85)
t = T(.3); save("freeze", filt(noise(.3), 2500, 9000) * np.minimum(1, t * 50) * np.minimum(1, (.3 - t) * 20), .4)
# lazos continuos: ruido periódico para que no se note la unión
def loop(n, f0, harm, rough, cut, d=1.0, am=0):
    t = T(d); x = sum(np.sin(2 * np.pi * round(f0 * k * d) / d * t + k) / k ** .7 for k in harm)
    y = filt(np.tile(noise(d), 3), None, cut)[int(d * SR):int(2 * d * SR)]; x = x + rough * y / y.std()
    if am: x *= .35 + .65 * (.5 + .5 * np.sin(2 * np.pi * round(am * d) / d * t)) ** 3
    x = np.tanh(x * .7); x = x / np.abs(x).max()
    with wave.open(f"{sys.argv[1]}/{n}.wav", "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", "")); w.writeframes((x * .7 * 32767).astype("<i2").tobytes())
loop("engine", 42, range(1, 9), .5, 500); loop("rotor", 30, (1, 2, 3), 1.6, 900, 1.0, 13); loop("prop", 88, range(1, 8), .5, 1200, 1.0, 44); loop("drone", 310, (1, 2, 3, 5), .2, 4000); loop("saw", 96, range(1, 14), .6, 3500, 1.0, 24)
t = T(6.0); y = filt(np.tile(noise(6.0), 3), 90, 420)[int(6 * SR):int(12 * SR)]; y *= .6 + .4 * np.sin(2 * np.pi * t / 6) * np.sin(2 * np.pi * t / 2)
with wave.open(f"{sys.argv[1]}/wind.wav", "wb") as w:
    w.setparams((1, 2, SR, 0, "NONE", "")); w.writeframes((y / np.abs(y).max() * .5 * 32767).astype("<i2").tobytes())
