"""《右江河谷》原创配乐与闪避音效。仅重制音频时需要 numpy 和 ffmpeg。"""
import math
from pathlib import Path
import subprocess

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "godot/sound"
RATE = 32000
BEAT = 0.75
BARS = 32
FRAMES = int(RATE * BEAT * 4 * BARS)
RNG = np.random.default_rng(713)
TAU = math.tau

# 竖向音层共用和声、拍号和循环点。长笛与钢琴对答，钟琴只落在留白处。
HARMONY = [
    (43, 50, 59, 62, 69), (42, 50, 57, 62, 64), (40, 47, 55, 62, 67), (36, 43, 55, 59, 64),
    (45, 52, 60, 64, 67), (47, 55, 62, 67, 71), (36, 43, 55, 59, 64), (38, 45, 54, 62, 67),
    (40, 47, 55, 59, 66), (47, 54, 57, 62, 66), (36, 43, 55, 59, 64), (43, 50, 59, 62, 69),
    (45, 52, 60, 64, 67), (43, 50, 59, 62, 67), (38, 45, 55, 62, 64), (38, 45, 54, 62, 69)
]
# 八分音符位置、音高、时值。第二轮换成木琴与长笛的变奏。
MELODY = [
    [(0, 71, 2), (3, 74, 1), (4, 76, 3)], [(1, 74, 2), (4, 69, 3)],
    [(0, 67, 2), (2, 71, 2), (5, 74, 1), (6, 76, 2)], [(0, 79, 5), (6, 76, 1)],
    [(0, 72, 2), (3, 71, 1), (4, 69, 3)], [(2, 67, 2), (4, 71, 4)],
    [(1, 72, 2), (4, 64, 2), (6, 67, 1)], [(0, 69, 5)],
    [(0, 71, 1), (2, 74, 1), (3, 76, 2), (6, 79, 2)], [(0, 78, 4), (5, 74, 2)],
    [(0, 76, 1), (1, 79, 2), (4, 83, 3)], [(1, 81, 1), (2, 79, 3), (6, 74, 2)],
    [(0, 76, 4), (5, 72, 1), (6, 69, 2)], [(1, 71, 2), (4, 67, 3)],
    [(0, 64, 1), (2, 67, 2), (4, 69, 3)], [(0, 66, 4), (6, 69, 1), (7, 71, 1)]
]


def times(seconds):
    return np.arange(round(seconds * RATE), dtype=np.float32) / RATE


def add(layer, start, wave, level, pan=0):
    pos = round(RATE * start) % len(layer)
    parts = (wave[:, None] * level * np.sqrt([(1 - pan) / 2, (1 + pan) / 2])).astype("f")
    end = min(len(parts), len(layer) - pos)
    layer[pos:pos + end] += parts[:end]
    if end < len(parts):
        layer[:len(parts) - end] += parts[end:]


def note(layer, instrument, beat, key, duration, volume, pan=0, rng=RNG):
    hz = 440 * 2 ** ((key - 69) / 12)
    length = duration * BEAT
    t = times(length + (0.16 if instrument == "flute" else 1.4))
    phase = t * (TAU * hz)
    if instrument == "flute":
        phase += 0.24 * np.sin(31 * t) * (1 - np.exp(-3 * t)) + 0.5 * np.exp(-24 * t)
        wave = np.sin(phase) + 0.113 * np.sin(phase * 2) + 0.065 * np.sin(phase * 3)
        wave += rng.normal(0, 0.008, t.size)
        wave *= (1 - np.exp(-19 * t)) * np.exp(-np.maximum(0, t - length * 0.72) * 13)
    elif instrument == "bells":
        wave = np.sin(phase) * np.exp(-2.0 * t) + 0.28 * np.sin(phase * 2.68) * np.exp(-4.8 * t)
        wave += 0.11 * np.sin(phase * 4.27) * np.exp(-7.5 * t)
    elif instrument == "pizz":
        wave = sum((0.87, 0.68, 0.31, 0.18, 0.13, 0.07)[j] *
                   np.sin(phase * (j + 1) + 0.38 * np.exp(-15 * t)) *
                   np.exp(-(5.1 + j * 2.2) * t) for j in range(6))
    elif instrument == "wood":
        wave = np.sin(phase) * np.exp(-5.2 * t) + 0.25 * np.sin(phase * 3.96) * np.exp(-17 * t)
    elif instrument == "bow":
        wave = sum(np.sin(phase * (j + 1) + np.sin(29 * t) * 0.14) / (j + 1) ** 1.4 for j in range(6))
        wave += np.sin(phase * 0.998) * 0.53
        wave *= (1 - np.exp(-10 * t)) * np.exp(-np.maximum(0, t - length * 0.62) * 5.4)
    else:
        wave = np.zeros_like(t)
        for i, weight in enumerate([1, 0.49, 0.22, 0.112, 0.05, 0.041, 0.019], 1):
            detuned = phase * i * (1 + 0.000082 * i * i)
            wave += weight * (np.sin(detuned) + 0.39 * np.sin(detuned * 1.0017)) * np.exp(-t * (0.68 + i * 0.41))
        wave *= np.exp(-np.maximum(0, t - length) * 3.5)
    wave *= np.minimum(1, t * 195) * np.minimum(1, (t[-1] - t) * 20)
    add(layer, beat * BEAT + rng.uniform(-0.009, 0.009), wave, volume * rng.uniform(0.9, 1.05), pan)


def score(name):
    layer = np.zeros((FRAMES, 2), dtype="f")
    for n in range(BARS):
        chord = HARMONY[n % 16]
        start = n * 4
        if name in ("valley", "room"):
            note(layer, "piano", start, chord[0], 3.7, 0.33, -0.29)
            for j, idx in enumerate([1, 2, 3] if n % 2 else [1, 2, 3, 2]):
                note(layer, "piano", start + 0.5 * (j + 1), chord[idx], 1.8, 0.20 - j * 0.024, -0.13)
            if n % 4 == 3:
                note(layer, "piano", start + 3.1, chord[1], 0.79, 0.13, -0.3)
        if name in ("valley", "flute", "room", "finale"):
            for i, (offset, key, span) in enumerate(MELODY[n % 16]):
                if name == "flute":
                    if n % 8 in (0, 2, 4) or (n % 3 == 1 and not i):
                        continue
                    note(layer, "flute", start + offset / 2 + 0.023, key, span / 2, 0.4, 0.26)
                if name == "valley" and (n < 16 or n % 4 != 1 or i == 0):
                    note(layer, "piano", start + offset / 2, key, span / 2, 0.43 if n < 16 else 0.34, 0.18)
                if name == "room":
                    note(layer, "wood", start + offset / 2, key - 12, span / 2, 0.46, 0.22)
                if name == "finale":
                    note(layer, "bells", start + offset / 2, key + 12, span / 2, 0.32, 0.32)
                    note(layer, "bow", start + offset / 2, key - 12, span / 2, 0.28, -0.22)
        elif name == "bells":
            if n % 2:
                note(layer, "bells", start + 2.74, chord[3] + 12, 0.93, 0.42, -0.25)
                note(layer, "bells", start + 3.26, chord[4] + 12, 1.7, 0.34, 0.45)
            elif n % 4 == 2:
                note(layer, "bells", start + 1.6, chord[2] + 12, 1.6, 0.26, 0.21)
        elif name == "pizz":
            for i, idx in enumerate([0, 2, 1, 3, 4, 1]):
                note(layer, "pizz", start + (0, 0.74, 1.5, 2, 2.7, 3.5)[i], chord[idx], 0.5, 0.48 if i == 0 else 0.31, (-1) ** i * 0.35)
        elif name == "fair":
            for i in range(3):
                note(layer, "bow", start + 0.04 * i, chord[2 + i], 4.8, 0.15, (i - 1) / 2)
            if n % 2 == 0:
                for i in range(3):
                    note(layer, "bells", start + 0.23 * i, chord[i + 2] + 12, 0.8, 0.2, 0.4)
        elif name in ("chase", "train"):
            is_train = name == "train"
            for j, idx in enumerate([0, 1, 2, 0, 1, 2, 0, 1]):
                note(layer, "pizz", start + j * 0.5, chord[idx], 0.38, 0.45, -0.18)
                if j % 2 == 0 or is_train and j in (3, 7):
                    t = times(0.58)
                    drum = np.sin(65 * t * TAU - 2.8 * np.exp(-47 * t)) + 0.34 * np.sin(117 * t * TAU)
                    add(layer, (start + j * 0.5) * BEAT, drum * np.exp(-13 * t) * (1 - np.exp(-110 * t)), 0.7 if j == 0 else 0.39)
            if is_train:
                for offset, key, span in MELODY[n % 16]:
                    for j in [0, 2]:
                        note(layer, "bow", start + j + offset / 4, key - 12, span / 4, 0.27, 0.13)
            else:
                note(layer, "bow", start, chord[0], 3.5, 0.31)
    return layer


def stream():
    layer = np.zeros((FRAMES, 2), dtype="f")
    for side in range(2):
        noise = RNG.normal(0, 1, FRAMES)
        wind = np.convolve(noise, np.hanning(30) / 14, mode="same")
        layer[:, side] = (wind - np.convolve(wind, np.hanning(174) / 86, mode="same")) * 0.17
    for _ in range(700):
        t = times(RNG.uniform(0.05, 0.15))
        wave = np.sin(TAU * t * RNG.uniform(360, 1600) * (1 + t))
        add(layer, RNG.random() * FRAMES / RATE, wave * np.hanning(len(t)), RNG.uniform(0.003, 0.027), RNG.uniform(-1, 1))
    for start in (3.8, 16.0, 22.1, 49.4, 67.2, 83.0):
        for i in range(int(RNG.integers(2, 5))):
            t = times(0.22)
            phase = TAU * (t * RNG.uniform(1660, 2200) + t * t * 1850 - t ** 3 * 8800)
            add(layer, start + i * 0.28, np.sin(phase) * np.hanning(len(t)) ** 3, 0.086, math.sin(start))
    return layer


def write(name, wave, level):
    # 循环反射声将乐句尾部自然接回开头。
    data = wave.copy()
    for delay, gain in [(0.049, 0.14), (0.086, 0.11), (0.164, 0.08), (0.271, 0.065), (0.382, 0.051), (0.531, 0.036)]:
        data += np.roll(wave[:, ::-1], int(delay * RATE), axis=0) * gain
    gain = min(0.88 / np.max(np.abs(data)), level / np.sqrt(np.mean(data ** 2)))
    data *= gain
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-f", "f32le",
                    "-ar", str(RATE), "-ac", "2", "-i", "pipe:0", "-c:a", "vorbis",
                    "-strict", "experimental", "-b:a", "144k", str(OUT / "score" / (name + ".ogg"))],
                   input=data.tobytes(), check=True, timeout=90)
    print(name, "peak", round(float(np.abs(data).max()), 3), flush=True)


def dodge():
    t = times(0.41)
    wave = np.convolve(RNG.normal(0, 1, t.size), np.hanning(16) / 8, mode="same")
    wave *= np.sin(t / 0.41 * math.pi) ** 2 * np.exp(-2.5 * t)
    wave += np.sin(TAU * (410 * t - t ** 2 * 395)) * np.sin(t / 0.41 * math.pi) ** 4 * 0.072
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-f", "f32le", "-ar",
                    str(RATE), "-ac", "1", "-i", "pipe:0", str(OUT / "dodge.wav")],
                   input=wave.astype("f").tobytes(), check=True, timeout=30)


if __name__ == "__main__":
    (OUT / "score").mkdir(exist_ok=True)
    dodge()
    write("stream", stream(), 0.036)
    for track in ("valley", "flute", "bells", "pizz", "room", "fair", "chase", "train", "finale"):
        write(track, score(track), 0.1)

