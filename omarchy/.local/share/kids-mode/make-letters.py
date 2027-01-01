#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["piper-tts==1.3.0", "pyworld==0.3.5", "numpy<3", "setuptools<81"]
# ///
"""Sings A to Z for kids mode: one clip per letter, each on its note of the ABC song."""
import os, subprocess, sys, wave

import numpy as np
import pyworld
from piper import PiperVoice, SynthesisConfig

VOICE = "en_US-lessac-medium"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sounds")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "kids-mode")
FRAME = 0.005
C, D, E, F, G, A = 261.63, 293.66, 329.63, 349.23, 392.0, 440.0

# Phonemes, because a lone letter is sometimes read as a word ("a", "I").
LETTERS = {
    "a": ("ˈeɪ", C), "b": ("bˈiː", C), "c": ("sˈiː", G), "d": ("dˈiː", G), "e": ("ˈiː", A), "f": ("ˈɛf", A),
    "g": ("dʒˈiː", G), "h": ("ˈeɪtʃ", F), "i": ("ˈaɪ", F), "j": ("dʒˈeɪ", E), "k": ("kˈeɪ", E), "l": ("ˈɛl", D),
    "m": ("ˈɛm", D), "n": ("ˈɛn", D), "o": ("ˈoʊ", D), "p": ("pˈiː", C), "q": ("kjˈuː", G), "r": ("ˈɑːɹ", G),
    "s": ("ˈɛs", F), "t": ("tˈiː", E), "u": ("jˈuː", E), "v": ("vˈiː", D), "w": ("dˈʌbəljˌuː", G), "x": ("ˈɛks", F),
    "y": ("wˈaɪ", E), "z": ("zˈiː", D),
}
HELD = {"g": 1.0, "p": 1.0, "s": 0.85, "v": 1.0, "w": 0.95, "z": 1.2}


def load_voice():
    os.makedirs(CACHE, exist_ok=True)
    model = os.path.join(CACHE, VOICE + ".onnx")
    if not os.path.exists(model):
        subprocess.run([sys.executable, "-m", "piper.download_voices", "--data-dir", CACHE, VOICE], check=True)
    return PiperVoice.load(model)


def speak(voice, phonemes):
    config = SynthesisConfig(length_scale=1.5, noise_scale=0.3, noise_w_scale=0.3)
    chunks = list(voice.synthesize(f"[[{phonemes}]]", config))
    samples = np.concatenate([c.audio_float_array for c in chunks]).astype(np.float64)
    rate = chunks[0].sample_rate
    loud = np.flatnonzero(np.abs(samples) > 0.03 * np.abs(samples).max())
    # The voice can add a stray noise after the letter, so stop at the first real silence.
    gaps = np.flatnonzero(np.diff(loud) > 0.12 * rate)
    end = loud[gaps[0]] if len(gaps) else loud[-1]
    return samples[loud[0]:end + 1], rate


def sing(samples, rate, note, seconds, last_note):
    f0, times = pyworld.harvest(samples, rate, f0_floor=80, f0_ceil=500, frame_period=FRAME * 1000)
    spectrum = pyworld.cheaptrick(samples, f0, times, rate)
    breath = pyworld.d4c(samples, f0, times, rate)

    # Speech fades away where singing holds steady, so even the voiced part out.
    voiced = f0 > 0
    power = spectrum.sum(axis=1)
    level = np.median(power[voiced])
    spectrum[voiced] *= np.clip(level / power[voiced], 0.25, 12)[:, None] ** 0.7

    # Hold the vowel and leave the consonants at their spoken speed.
    extra = max(0, seconds / FRAME - len(f0))
    steps = 1 + voiced * extra / max(1, voiced.sum())
    ends = np.cumsum(steps)
    frames = np.minimum(np.searchsorted(ends, np.arange(int(ends[-1]))), len(f0) - 1)

    t = np.arange(len(frames)) * FRAME
    vibrato = 1 + 0.008 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.3) / 0.3, 0, 1)
    melody = np.where(t < t[-1] * 0.6, note, last_note)
    pitch = np.where(voiced[frames], melody * vibrato, 0.0)
    return pyworld.synthesize(pitch, spectrum[frames].copy(order="C"), breath[frames].copy(order="C"), rate, FRAME * 1000)


def save(name, samples, rate):
    fade = int(0.06 * rate)
    samples[-fade:] *= np.linspace(1, 0, fade)
    # Equal loudness, not equal peaks, or the hissy letters drop out of the tune.
    samples *= 0.16 / np.sqrt(np.mean(samples ** 2))
    samples = 0.9 * np.tanh(samples / 0.9)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((samples * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    voice = load_voice()
    for letter, (phonemes, note) in LETTERS.items():
        spoken, rate = speak(voice, phonemes)
        # "Double-u" steps down a note on its way to X.
        last_note = F if letter == "w" else note
        save("letter-" + letter, sing(spoken, rate, note, HELD.get(letter, 0.65), last_note), rate)
