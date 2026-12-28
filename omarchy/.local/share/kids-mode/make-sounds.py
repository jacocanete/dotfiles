#!/usr/bin/env python3
"""Writes the kids mode sounds: soft, short, and all about equally loud."""
import math, os, random, struct, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sounds")
random.seed(7)


def tone(seconds, freq, env, shape=math.sin):
    """freq and env are functions of 0..1 progress through the sound."""
    n, phase, out = int(seconds * RATE), 0.0, []
    for i in range(n):
        p = i / n
        phase += 2 * math.pi * freq(p) / RATE
        out.append(shape(phase) * env(p))
    return out


def reedy(x):  # a softened sawtooth, for voices and horns
    return sum(math.sin(k * x) / k for k in range(1, 7)) * 0.6


def bell(x):
    return math.sin(x) + 0.35 * math.sin(3.93 * x) + 0.12 * math.sin(9.5 * x)


def pluck(power=5):
    return lambda p: min(1, p * 60) * math.exp(-power * p)


def swell(p):
    return math.sin(math.pi * p) ** 0.6


def mix(*parts):  # (start seconds, samples)
    out = [0.0] * max(int(s * RATE) + len(x) for s, x in parts)
    for s, x in parts:
        o = int(s * RATE)
        for i, v in enumerate(x):
            out[o + i] += v
    return out


def save(name, samples, level=0.3):
    peak = max(abs(v) for v in samples) or 1
    fade = int(0.008 * RATE)
    n = len(samples)
    data = bytearray()
    for i, v in enumerate(samples):
        edge = min(1, i / 60, (n - 1 - i) / fade)
        data += struct.pack("<h", int(v / peak * level * edge * 32767))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(bytes(data))


os.makedirs(OUT, exist_ok=True)
scale = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5, 1567.98, 1760.0]
for i, f in enumerate(scale):  # no wrong notes in this scale, whatever she types
    save(f"note{i}", tone(0.7, lambda p, f=f: f, pluck(6), bell), 0.28)

save("pop", tone(0.12, lambda p: 300 + 900 * p, pluck(4)))
save("bubble", mix(*[(k * 0.09, tone(0.1, lambda p, k=k: 350 + 120 * k + 700 * p, pluck(3))) for k in range(4)]))
save("boing", tone(0.8, lambda p: 190 + 110 * math.exp(-2 * p) * math.sin(2 * math.pi * 11 * p) + 90 * p, pluck(3), reedy))
save("whistle-up", tone(0.55, lambda p: 500 + 1300 * p * p, swell))
save("whistle-down", tone(0.7, lambda p: 1700 - 1250 * p, swell))
save("sparkle", mix(*[(k * 0.055, tone(0.5, lambda p, f=random.choice(scale) * 2: f, pluck(7), bell)) for k in range(9)]), 0.22)
save("giggle", mix(*[(k * 0.13, tone(0.11, lambda p, k=k: 720 - 35 * k + 260 * math.sin(math.pi * p), swell, reedy)) for k in range(6)]), 0.25)
save("quack", mix(*[(k * 0.24, tone(0.19, lambda p: 330 - 110 * p, swell, lambda x: math.tanh(3 * reedy(x)))) for k in range(2)]), 0.2)
save("meow", tone(0.75, lambda p: 520 + 330 * math.sin(math.pi * min(1, p * 1.25)) - 120 * p, swell, reedy), 0.25)
save("chirp", mix(*[(k * 0.12, tone(0.08, lambda p: 2100 + 900 * math.sin(math.pi * p), swell)) for k in range(4)]), 0.18)
save("honk", mix((0, tone(0.18, lambda p: 392, swell, reedy)), (0, tone(0.18, lambda p: 494, swell, reedy)),
                 (0.24, tone(0.3, lambda p: 392, swell, reedy)), (0.24, tone(0.3, lambda p: 494, swell, reedy))), 0.22)
save("tada", mix(*[(0, tone(0.18, lambda p, f=f: f, pluck(3), bell)) for f in (523.25, 659.25, 783.99)],
                 *[(0.18, tone(1.1, lambda p, f=f: f, pluck(4), bell)) for f in (659.25, 783.99, 1046.5, 1318.5)]), 0.32)
