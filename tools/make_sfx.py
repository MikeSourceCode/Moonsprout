#!/usr/bin/env python3
"""Synthesises Moonsprout's sound effects into audio/sfx/*.wav (16-bit, mono, 44.1 kHz).

Everything is generated from noise and oscillators, so there is nothing to license: the sounds are original
and released under the repository's licence. Run it again after tuning a recipe:

    python3 tools/make_sfx.py            # needs numpy and scipy

then let Godot re-import (open the editor, or `godot --headless --import`).

To replace one with a generated or recorded sound (for example Stable Audio Open, whose output you may use
under its own licence terms, or a CC0 pack), drop a mono 44.1 kHz WAV with the same name into audio/sfx/ and
remove its recipe from SOUNDS. The names are what sfx.gd asks for. Prompt ideas for an AI generator are in
tools/README.md.
"""
import os
import wave
import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "sfx")
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(seconds):
    return rng.standard_normal(int(SR * seconds))


def lp(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, "low", fs=SR, output="sos"), x)


def hp(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def env_decay(n, tau):
    return np.exp(-np.arange(n) / SR / tau)


def attack(x, seconds):
    n = min(len(x), max(1, int(SR * seconds)))
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    return x


def sweep(f0, f1, seconds, shape="exp"):
    tt = t(seconds)
    k = tt / seconds
    f = f0 * (f1 / f0) ** k if shape == "exp" else f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def slow_noise(seconds, hz):
    """Smooth random wobble in 0..1."""
    x = lp(noise(seconds), hz, 1)
    x = (x - x.min()) / (x.max() - x.min() + 1e-9)
    return x


def loopable(x, xf=0.3):
    """Cross-fade the tail into the head so the loop has no click."""
    n = len(x) - int(SR * xf)
    c = int(SR * xf)
    y = x[:n].copy()
    fade = np.linspace(0, 1, c)
    y[:c] = x[:c] * fade + x[n:n + c] * (1 - fade)
    return y


def norm(x, peak=0.8):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


# ------------------------------------------------------------------ recipes
def torch_loop():
    d = 2.6
    hiss = hp(noise(d), 1800) * (0.35 + 0.65 * slow_noise(d, 9))
    roar = lp(noise(d), 380) * (0.7 + 0.5 * slow_noise(d, 3))
    mid = bp(noise(d), 500, 1600) * 0.35 * slow_noise(d, 14)
    pops = np.zeros(int(SR * d))
    for _ in range(26):
        i = rng.integers(0, len(pops) - 600)
        pops[i:i + 400] += hp(noise(400 / SR), 1200)[:400] * env_decay(400, 0.004) * rng.uniform(0.6, 1.8)
    return loopable(norm(0.55 * hiss + roar + mid + 0.5 * pops, 0.55) , 0.35)


def thruster_loop():
    d = 3.6
    rumble = lp(noise(d), 260, 3) * (0.8 + 0.4 * slow_noise(d, 2))
    body = lp(noise(d), 900) * 0.7
    hiss = bp(noise(d), 1500, 5000) * 0.25
    tone = (np.sin(2 * np.pi * 52 * t(d)) + 0.5 * np.sin(2 * np.pi * 104 * t(d) + 1)) * 0.25
    return loopable(norm(rumble + body + hiss + tone, 0.6), 0.4)


def axe_swing():
    d = 0.32
    x = bp(noise(d), 500, 3200) * np.sin(np.pi * t(d) / d) ** 2
    x = x * (0.4 + 0.6 * np.linspace(0, 1, len(x)))
    return norm(x, 0.5)


def axe_hit():
    d = 0.7
    tt = t(d)
    thump = np.sin(2 * np.pi * 110 * tt) * env_decay(len(tt), 0.07)
    crack = bp(noise(d), 800, 6000) * env_decay(len(tt), 0.02)
    ring = sum(a * np.sin(2 * np.pi * f * tt) * env_decay(len(tt), tau)
               for f, a, tau in [(1180, 0.5, 0.22), (1870, 0.35, 0.16), (2650, 0.25, 0.12), (3410, 0.15, 0.08)])
    return norm(1.0 * thump + 0.9 * crack + 0.55 * ring)


def claw_launch():
    d = 0.5
    whir = sweep(260, 950, d) * 0.5 + sweep(520, 1900, d) * 0.2
    whir = np.sign(whir) * np.abs(whir) ** 0.7                 # a rough, mechanical edge
    puff = hp(noise(d), 2500) * env_decay(int(SR * d), 0.08) * 0.7
    click = np.zeros(int(SR * d))
    click[:200] = hp(noise(200 / SR), 1500) * env_decay(200, 0.005)
    return norm((whir * np.sin(np.pi * t(d) / d) ** 0.5 + puff + click * 1.2), 0.7)


def claw_grab():
    d = 0.3
    tt = t(d)
    thud = np.sin(2 * np.pi * 170 * tt) * env_decay(len(tt), 0.05)
    clink = (np.sin(2 * np.pi * 2400 * tt) + 0.6 * np.sin(2 * np.pi * 3700 * tt)) * env_decay(len(tt), 0.025)
    grit = bp(noise(d), 600, 4000) * env_decay(len(tt), 0.03)
    return norm(thud + 0.7 * clink + 0.6 * grit)


def claw_retract():
    d = 0.55
    whir = sweep(900, 280, d) * 0.5 + sweep(1800, 560, d) * 0.15
    whir = np.sign(whir) * np.abs(whir) ** 0.7
    tail = np.zeros(int(SR * d))
    tail[-300:] = hp(noise(300 / SR), 1200) * env_decay(300, 0.01)
    return norm(attack(whir, 0.02) * np.linspace(1, 0.5, len(whir)) + tail * 0.9, 0.6)


def hatch():
    d = 1.0
    tt = t(d)
    clunk = np.sin(2 * np.pi * 95 * tt) * env_decay(len(tt), 0.09) + 0.6 * bp(noise(d), 400, 3000) * env_decay(len(tt), 0.03)
    hiss = hp(noise(d), 3000) * env_decay(len(tt), 0.35) * 0.4
    latch = np.zeros(len(tt))
    i = int(SR * 0.22)
    latch[i:i + 300] = hp(noise(300 / SR), 1500) * env_decay(300, 0.01)
    return norm(clunk + hiss + latch * 0.8, 0.7)


def land_thud():
    d = 1.6
    tt = t(d)
    boom = sweep(70, 32, d) * env_decay(len(tt), 0.35)
    rumble = lp(noise(d), 180, 3) * env_decay(len(tt), 0.5)
    dust = bp(noise(d), 300, 2500) * env_decay(len(tt), 0.18)
    return norm(attack(1.0 * boom + 0.9 * rumble + 0.35 * dust, 0.004), 0.85)


def ground_pound():
    d = 1.8
    tt = t(d)
    boom = sweep(80, 28, d) * env_decay(len(tt), 0.4)
    crack = hp(noise(d), 1500) * env_decay(len(tt), 0.03)
    debris = bp(noise(d), 400, 3500) * env_decay(len(tt), 0.25) * (0.6 + 0.4 * slow_noise(d, 30))
    rumble = lp(noise(d), 160, 3) * env_decay(len(tt), 0.6)
    return norm(attack(1.0 * boom + 0.7 * crack + 0.5 * debris + 0.8 * rumble, 0.002), 0.9)


def land_soft():
    d = 0.3
    tt = t(d)
    return norm(lp(noise(d), 700) * env_decay(len(tt), 0.07) + 0.6 * np.sin(2 * np.pi * 85 * tt) * env_decay(len(tt), 0.05), 0.5)


def jump():
    d = 0.22
    x = bp(noise(d), 600, 2600) * np.sin(np.pi * t(d) / d)
    return norm(x * np.linspace(0.5, 1, len(x)), 0.35)


def hurt():
    d = 0.45
    tt = t(d)
    buzz = (signal.square(2 * np.pi * 210 * tt) + signal.square(2 * np.pi * 223 * tt)) * 0.3
    zap = bp(noise(d), 800, 5000) * env_decay(len(tt), 0.05)
    drop = np.sin(2 * np.pi * np.cumsum(520 * (0.45) ** (tt / d)) / SR) * 0.5
    return norm(attack((buzz + drop) * env_decay(len(tt), 0.18) + zap, 0.003), 0.7)


def pickup():
    d = 0.3
    a = np.sin(2 * np.pi * 880 * t(d)) * env_decay(int(SR * d), 0.08)
    b = np.zeros(len(a))
    k = int(SR * 0.08)
    b[k:] = (np.sin(2 * np.pi * 1320 * t(d))[:len(a) - k]) * env_decay(len(a) - k, 0.1)
    return norm(attack(a + b, 0.004), 0.5)


def chime():
    d = 1.6
    out = np.zeros(int(SR * d))
    for i, f in enumerate([784.0, 988.0, 1175.0, 1568.0]):
        s = int(SR * 0.11 * i)
        tt = t(d - 0.11 * i)
        tone = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2.01 * tt)) * env_decay(len(tt), 0.5)
        out[s:s + len(tt)] += tone[:len(out) - s]
    return norm(attack(out, 0.004), 0.55)


def gate_open():
    d = 2.6
    tt = t(d)
    drone = sweep(70, 260, d) * (np.linspace(0.2, 1, len(tt)) ** 1.5)
    shimmer = sum(np.sin(2 * np.pi * f * tt + p) for f, p in [(523, 0), (659, 1.3), (784, 2.1), (1046, 0.7)]) * 0.08
    swell = bp(noise(d), 300, 3000) * np.sin(np.pi * tt / d) ** 2 * 0.5
    fade = np.minimum(1, (d - tt) / 0.6)
    return norm((drone * 0.7 + shimmer * np.linspace(0, 1, len(tt)) + swell) * fade, 0.6)


def build_place():
    d = 0.6
    out = np.zeros(int(SR * d))
    for at, f in [(0.0, 140), (0.16, 110)]:
        s = int(SR * at)
        tt = t(d - at)
        hit = np.sin(2 * np.pi * f * tt) * env_decay(len(tt), 0.06) + 0.7 * bp(noise(d - at), 500, 3500) * env_decay(len(tt), 0.025)
        m = min(len(out) - s, len(hit))
        out[s:s + m] += hit[:m]
    for k in range(5):                                          # ratchet
        s = int(SR * (0.3 + 0.05 * k))
        out[s:s + 150] += hp(noise(150 / SR), 2000) * env_decay(150, 0.004) * 0.6
    return norm(out, 0.7)


def jet_loop():
    d = 2.4
    hiss = bp(noise(d), 1800, 7500) * (0.8 + 0.3 * slow_noise(d, 5))
    body = lp(noise(d), 700) * 0.35
    return loopable(norm(hiss + body, 0.5), 0.3)


def stud():
    d = 0.32
    a = np.sin(2 * np.pi * 1318 * t(d)) * env_decay(int(SR * d), 0.07)
    b = np.zeros(len(a))
    k = int(SR * 0.07)
    b[k:] = np.sin(2 * np.pi * 1976 * t(d))[:len(a) - k] * env_decay(len(a) - k, 0.12)
    return norm(attack(a + b + 0.2 * np.sin(2 * np.pi * 2637 * t(d)) * env_decay(len(a), 0.05), 0.002), 0.45)


def stomp():
    d = 0.7
    thud = sweep(70, 28, d) * env_decay(int(SR * d), 0.18)
    crunch = lp(noise(d), 500) * env_decay(int(SR * d), 0.09)
    return norm(attack(thud + crunch * 0.8, 0.003), 0.8)


def roar():
    d = 1.3
    base = np.sin(2 * np.pi * (70 + 25 * np.sin(2 * np.pi * 6 * t(d))) * t(d))
    grit = lp(noise(d), 900) * 0.8
    env = np.minimum(1, t(d) / 0.15) * env_decay(int(SR * d), 0.7)
    return norm((base * 0.6 + grit) * env, 0.7)


def shutter():
    d = 0.22
    a = bp(noise(d), 1500, 6000) * env_decay(int(SR * d), 0.012)
    b = np.zeros(len(a))
    k = int(SR * 0.09)
    b[k:] = (bp(noise(d), 1000, 4000) * env_decay(int(SR * d), 0.02))[:len(a) - k]
    return norm(a + b, 0.6)


def boss_beats():
    """A driving four-on-the-floor loop (140 bpm, 4 bars) that fades in over the music near the boss."""
    bpm = 140.0
    beat = 60.0 / bpm
    beats = 16
    n = int(SR * beat * beats)
    out = np.zeros(n + SR)

    def put(x, at):
        i = int(at * SR)
        out[i:i + len(x)] += x[:len(out) - i]

    kick = sweep(130, 42, 0.32) * env_decay(int(SR * 0.32), 0.09)
    hat = hp(noise(0.08), 6000) * env_decay(int(SR * 0.08), 0.015) * 0.35
    snare = (bp(noise(0.2), 1500, 5000) * env_decay(int(SR * 0.2), 0.05) + 0.5 * np.sin(2 * np.pi * 190 * t(0.2)) * env_decay(int(SR * 0.2), 0.04)) * 0.7
    notes = [55.0, 55.0, 65.4, 49.0]           # A1 A1 C2 G1 per bar, a 1-bar bass riff each 8th
    for b in range(beats):
        put(kick, b * beat)
        put(hat, b * beat + beat * 0.5)
        if b % 4 in (1, 3):
            put(snare, b * beat)
        f = notes[(b // 4) % 4]
        for e in range(2):
            d = beat * 0.5
            bass = (np.sin(2 * np.pi * f * t(d)) + 0.4 * np.sin(2 * np.pi * f * 2 * t(d))) * env_decay(int(SR * d), 0.18) * 0.55
            put(attack(bass, 0.004), b * beat + e * d)
    out[:SR] += out[n:n + SR]                   # the last ring-out wraps round to the start
    return norm(np.tanh(1.6 * out[:n]), 0.7)


SOUNDS = {
    "torch_loop": torch_loop, "thruster_loop": thruster_loop, "axe_swing": axe_swing, "axe_hit": axe_hit,
    "claw_launch": claw_launch, "claw_grab": claw_grab, "claw_retract": claw_retract, "hatch": hatch,
    "land_thud": land_thud, "ground_pound": ground_pound, "land_soft": land_soft, "jump": jump,
    "hurt": hurt, "pickup": pickup, "chime": chime, "gate_open": gate_open, "build_place": build_place,
    "jet_loop": jet_loop, "stud": stud, "stomp": stomp, "roar": roar, "shutter": shutter, "boss_beats": boss_beats,
}


def write(name, x):
    x = np.clip(x, -1, 1)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n, fn in SOUNDS.items():
        x = fn()
        write(n, x)
        print("%-14s %5.2f s" % (n, len(x) / SR))
