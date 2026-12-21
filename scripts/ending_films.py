"""按分镜重制过场。日常打包直接使用成片，无需渲染、联网或安装制片依赖。"""
import argparse
import json
import math
import os
from pathlib import Path
import subprocess
import tempfile

import numpy as np

from score import BEAT, RATE, TAU, add, note, times
from valley import PROJECT, find_godot

STORIES = ("apples", "clock", "bridge", "park", "train")
FILMS = PROJECT / "films"


def effects(name, seconds):
    """动作音按镜头里的时刻放置。游戏用单独的音效轨以便调节音量。"""
    rng = np.random.default_rng(709 + STORIES.index(name))
    audio = np.zeros(((seconds + 8) * RATE, 2), dtype="f")

    def chime(start, hz, level, pan=0, decay=2.6):
        t = times(5.5 / decay)
        ring = sum(w * np.sin(TAU * hz * f * t) * np.exp(-decay * d * t)
                   for f, w, d in [(1, 0.85, 1), (2.016, .27, 1.3), (2.84, .23, 1.8),
                                   (4.46, .14, 2.7), (5.15, .07, 3)])
        add(audio, start, ring * np.minimum(t * 140, 1), level, pan)

    def tap(start, hz, level, pan=0):
        t = times(.23)
        wave = np.sin(TAU * hz * t + 2.1 * np.exp(-58 * t))
        wave += .27 * np.sin(TAU * hz * 2.41 * t) + rng.normal(0, .22, t.size)
        add(audio, start, wave * np.exp(-34 * t) * np.minimum(t * 560, 1), level, pan)

    def rush(start, duration, level, pan=0, softness=24):
        t = times(duration)
        wave = np.convolve(rng.normal(0, 1, t.size), np.hanning(softness), "same")
        window = np.sin(np.pi * t / duration) ** 1.4
        add(audio, start, window * wave / math.sqrt(softness), level, pan)

    def birds(start):
        for i in range(4):
            t = times(0.22)
            phase = TAU * (t * (1720 + 160 * (i % 3)) + t ** 2 * 1950 - t ** 3 * 8600)
            add(audio, start + i * .265, np.sin(phase) * np.hanning(len(t)) ** 3, .033, -.46 + i * .21)

    if name == "park":
        for i, note in enumerate([392, 494, 587, 784, 988, 1175, 1568]):
            chime(.31 + .18 * i, note, .105 - i * .009, .52 * math.sin(i * 1.0))
        rush(5.4, 2.15, .035)
        rush(9.54, 2.12, .025, -.5)
        for i, start in enumerate([2.75, 3.75, 8.70, 9.75, 11.72, 12.13, 12.51]):
            pan = [-.5, .57, -.56, -.72, -.55, .68, -.3][i]
            tap(start, 85, .245, pan)
            t = times(.67)
            boom = np.sin(TAU*(65*t + .65*(1-np.exp(-42*t))))
            add(audio, start, boom*np.minimum(240*t, 1)*np.exp(-8*t), .145, pan)
            rush(start, .64, .087, pan, 95)
            for _ in range(14):
                tap(start + rng.uniform(.05, .85), rng.uniform(1120, 2160), .022, pan)
    elif name == "clock":
        for i in range(10):
            tap(.24 + i * .195, 536 if i % 2 else 685, .068)
        for start, hz, gain in [(2.18, 392, .15), (3.93, 294, .12), (5.65, 392, .095),
                                (8.08, 392, .059), (10.99, 392, .075)]:
            chime(start, hz * .5, gain*1.5, -.23, .94)
            chime(start, hz * 1.47, gain*.39, .19, 1.41)
            tap(start, hz * 1.14, gain*.54, -.23)
            chime(start + .012, hz, gain * .91, .05, 1.18)
            chime(start + .48, hz * .501, gain * .54, .77, .76)
        birds(7.28)
        birds(11.68)
    elif name == "bridge":
        for start in (0, 3.8, 8):
            rush(start, 5.8, .034, -.23, 36)
            rush(start, 6, .028, .41, 74)
        for i in range(5):
            tap(.55 + .37 * i, 186 + 26 * i, .172, -.47 + i * .19)
        for i in range(24):
            tap(2.64 + .213 * i, 163 + (i % 4) * 28, .076, -.49 + i * .04)
        birds(1.74)
        birds(10.63)
        chime(7.57, 784, .083)
    elif name == "apples":
        birds(.75)
        birds(11.02)
        for i in range(17):
            tap(.09 + .135 * i, rng.uniform(119, 192), .052, -.64 + .053 * i)
        for i, start in enumerate([2.54, 5.62, 8.48, 9.16, 9.84, 10.52]):
            rush(start - .56, .51, .048, -.28)
            tap(start, 287, .11)
            chime(start, [588, 784, 784, 988, 1175, 1568][i], .078, .32)
    else:
        whistle = subprocess.check_output(["ffmpeg", "-v", "error", "-i", PROJECT / "sound/whistle.wav",
                                          "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], timeout=30)
        add(audio, .23, np.frombuffer(whistle, dtype="f"), .35)
        rush(.16, 2.48, .069, .54)
        t = .83
        while t < seconds:
            gain = .133 if t < 5.55 or t > 9.9 else .052
            tap(t, 132, gain)
            tap(t + .113, 176, gain * .72)
            rush(t, .26, gain * .51, .28, 39)
            t += max(.315, .68 - t * .059)
        chime(5.92, 784, .095)
        birds(10.87)

    out = audio[:seconds * RATE].copy()
    for delay, gain in [(.083, .19), (.163, .12), (.298, .094), (.445, .062)]:
        n = round(delay * RATE)
        out[n:] += gain * audio[:len(out)-n, ::-1]
    out[-RATE:] *= np.linspace(1, 0, RATE)[:, None]
    return out


# 每个故事以各自的节拍落到最后一个镜头。旋律中的 0 给人物对白留空。
# 时间、低音、和弦从低到高的三音、八分音符上的旋律。
CUES = {
    "apples": ("wood", [
        (.12, 43, (59, 62, 67), (71, 74, 76, 0, 74, 0, 71, 0)),
        (2.54, 40, (55, 59, 64), (67, 0, 71, 0, 0, 69, 71, 0)),
        (5.60, 36, (55, 60, 64), (76, 0, 79, 0, 0, 76, 74, 0)),
        (8.14, 38, (57, 62, 66), (69, 0, 0, 0, 74, 0, 76, 78)),
        (10.86, 43, (59, 62, 67), (79, 0, 74, 0, 0, 0, 0, 0))]),
    "clock": ("piano", [
        (.11, 38, (54, 57, 62), (66, 0, 69, 0, 74, 0, 0, 0)),
        (2.18, 43, (55, 59, 62), (0, 0, 71, 0, 0, 0, 67, 0)),
        (5.65, 36, (55, 60, 64), (0, 0, 76, 0, 79, 0, 76, 0)),
        (8.08, 38, (57, 62, 67), (0, 0, 69, 0, 74, 0, 0, 0)),
        (10.99, 43, (55, 59, 62), (67, 71, 74, 0, 79, 0, 0, 0))]),
    "bridge": ("flute", [
        (.16, 48, (55, 60, 64), (64, 0, 67, 0, 69, 0, 72, 0)),
        (2.58, 43, (55, 59, 62), (71, 0, 0, 0, 67, 0, 0, 0)),
        (4.94, 45, (57, 60, 64), (69, 0, 0, 0, 64, 0, 67, 69)),
        (7.24, 43, (55, 59, 62), (74, 0, 0, 0, 0, 71, 0, 0)),
        (10.56, 48, (55, 60, 64), (72, 0, 76, 74, 72, 0, 0, 0))]),
    "park": ("bells", [
        (.29, 43, (55, 59, 62), (0, 0, 0, 0, 0, 0, 0, 0)),
        (2.45, 40, (55, 59, 64), (76, 0, 0, 71, 0, 74, 0, 0)),
        (4.25, 36, (55, 60, 64), (76, 0, 79, 0, 83, 0, 0, 0)),
        (5.99, 43, (55, 59, 62), (86, 0, 0, 0, 79, 0, 0, 0)),
        (8.70, 45, (57, 60, 64), (81, 0, 0, 0, 76, 0, 0, 0)),
        (10.32, 38, (57, 62, 66), (78, 0, 81, 0, 86, 0, 90, 0)),
        (11.96, 43, (59, 62, 67), (91, 0, 86, 0, 79, 0, 0, 0))]),
    "train": ("pizz", [
        (.21, 43, (55, 59, 62), (67, 0, 71, 74, 0, 0, 0, 0)),
        (2.35, 40, (55, 59, 64), (71, 0, 67, 0, 0, 0, 69, 71)),
        (4.03, 38, (57, 62, 66), (74, 0, 0, 0, 69, 0, 71, 74)),
        (5.64, 36, (55, 60, 64), (76, 0, 0, 0, 72, 0, 0, 0)),
        (7.84, 38, (57, 62, 66), (69, 0, 0, 74, 0, 78, 81, 78)),
        (10.00, 43, (55, 59, 62), (79, 0, 74, 0, 71, 0, 67, 0))])
}


def music(name, seconds):
    instrument, bars = CUES[name]
    rng = np.random.default_rng(2026 + STORIES.index(name))
    layer = np.zeros(((seconds + 6) * RATE, 2), dtype="f")

    def play(voice, t, key, length, gain, pan):
        note(layer, voice, t / BEAT, key, length / BEAT, gain, pan, rng)

    for i, (start, bass, chord, melody) in enumerate(bars):
        end = bars[i+1][0] if i+1 < len(bars) else seconds
        pulse = (end - start) / 8
        play("piano", start, bass, 6.4 * pulse, .26, -.22)
        for j, pitch in enumerate(chord):
            play("bow", start + .037*j, pitch, 9.5*pulse, .115, (j-1)*.54)
        for j, index in enumerate([0, 1, 2, 1, 0, 2, 1, 2]):
            if i == len(bars)-1 and j >= 4:
                break
            if name in ("clock", "bridge") and j % 2 == 0:
                continue
            play("pizz" if name in ("apples", "train") else "piano", start+pulse*j, chord[index],
                 2.25*pulse, .16 if j % 2 == 0 else .12, -.35 + .16*index)
        for j, key in enumerate(melody):
            if key:
                count = next((k-j for k in range(j+1, 8) if melody[k]), 8-j)
                length = min(4, count)*pulse
                play(instrument, start+pulse*j, key, length, .42, .19)
                if i == len(bars)-1:
                    play("piano", start+pulse*j+.016, key-12, length, .26, -.2)
    piece = layer[:seconds*RATE].copy()
    for delay, gain in [(.057, .16), (.133, .1), (.29, .08), (.449, .05)]:
        d = round(delay * RATE)
        piece[d:] += layer[:len(piece)-d, ::-1] * gain
    piece *= min(.63 / np.abs(piece).max(), .071 / np.sqrt(np.mean(piece**2)))
    if name == "clock":
        piece[:round(6.58*RATE)] *= np.interp(times(6.58), [0, 1.94, 2.15, 5.7, 6.58], [1, .84, .30, .51, 1])[:, None]
    piece[-RATE:] *= np.linspace(1, 0, RATE)[:, None] ** 1.3
    return piece


def soundtrack(info):
    name, seconds = info["name"], info["seconds"]
    foley = effects(name, seconds)
    song = music(name, seconds)
    dialogue = np.zeros_like(song)
    duck = np.ones(len(song), dtype="f")
    stop = 0
    timeline = times(seconds)
    for start, line in info["lines"]:
        voice = PROJECT / "sound/guide" / (line + ".mp3")
        raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", voice, "-ac", "1",
                                       "-ar", str(RATE), "-f", "f32le", "-"], timeout=30)
        samples = np.frombuffer(raw, dtype="f")[:, None]
        pos = round(start * RATE)
        if pos < stop or pos+len(samples) > len(song):
            raise ValueError("台词重叠或超过片长 " + line)
        stop = pos + len(samples)
        dialogue[pos:stop] = samples
        # 对白前 0.12 秒收低音乐，尾音过后再轻轻抬起。
        envelope = np.maximum(np.maximum(start-timeline, 0)/.12,
                              np.maximum(timeline-stop/RATE, 0)/.55)
        duck = np.minimum(duck, .32 + .68*np.minimum(envelope, 1))
    mix = .95*dialogue + .75*(foley + song * duck[:, None])
    peak = np.max(np.abs(mix))
    if peak > .91:
        mix *= .91/peak
    return mix, foley, song


def render(engine, folder, name, is_remix):
    display = ["--headless"] if is_remix else ["--windowed", "--resolution", "512x288", "--audio-driver", "Dummy"]
    result = subprocess.run([engine, *display, "--disable-vsync", "--fixed-fps", "30", "--max-fps", "0", "--path", PROJECT,
                             "--log-file", folder / "godot.log", "-s", "res://tests/film/render.gd",
                             "--", folder, str(STORIES.index(name)), "metadata" if is_remix else "movie"],
                            timeout=300, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if result.returncode or "ERROR:" in result.stdout or f"Film {name} frames " not in result.stdout:
        raise RuntimeError(result.stdout)
    print(result.stdout.strip(), flush=True)


def encode(folder, name, is_remix=False):
    encoder = os.environ.get("THEORA_FFMPEG", "ffmpeg")
    info = json.loads((folder / f"{name}.json").read_text())
    width, height, fps, seconds = (info[k] for k in ["width", "height", "fps", "seconds"])
    if info["name"] != name:
        raise ValueError("过场名不符 " + name)
    FILMS.mkdir(exist_ok=True)
    if is_remix:
        source = ["-i", FILMS / f"{name}.ogv"]
        video = ["-c:v", "copy"]
    else:
        raw = folder / f"{name}.rgba"
        if raw.stat().st_size != width * height * fps * seconds * 4:
            raise ValueError("过场帧数或画幅不符 " + name)
        source = ["-f", "rawvideo", "-pixel_format", "rgba", "-video_size", f"{width}x{height}",
                  "-framerate", str(fps), "-i", raw]
        video = ["-c:v", "libtheora", "-pix_fmt", "yuv420p", "-q:v", "8", "-g", "60"]
    mix, foley, song = soundtrack(info)
    audio = ["-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i"]
    vorbis = ["-c:a", "libvorbis", "-q:a", "6"]
    with tempfile.TemporaryDirectory(dir=FILMS) as work:
        movie = Path(work) / f"{name}.ogv"
        music_file = Path(work) / f"{name}.ogg"
        fx = folder / f"{name}.f32"
        fx.write_bytes(foley.tobytes())
        # 第一条立体声轨可以独立播放。游戏选第二轨，分别控制人声、配乐和动作声。
        subprocess.run([encoder, "-v", "error", *source, *audio, "pipe:0", *audio, fx,
                        "-map", "0:v:0", "-map", "1:a", "-map", "2:a", *video, *vorbis,
                        "-metadata:s:a:0", "title=Full mix", "-metadata:s:a:1", "title=Effects", movie],
                       input=mix.tobytes(), check=True, timeout=600)
        subprocess.run([encoder, "-v", "error", *audio, "pipe:0", *vorbis, music_file],
                       input=song.tobytes(), check=True, timeout=60)
        subprocess.run([encoder, "-loglevel", "error", "-xerror", "-i", movie, "-map", "0", "-f", "null", "-"],
                       check=True, timeout=120)
        music_file.replace(FILMS / music_file.name)
        movie.replace(FILMS / movie.name)
    print("已合成", name, "音画", seconds, "秒", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*", help="选填 apples clock bridge park train")
    parser.add_argument("--remix", action="store_true", help="保留原视频画面，只更新声音")
    args = parser.parse_args()
    if set(args.names) - set(STORIES):
        parser.error("故事名不正确")
    engine = find_godot()
    for name in args.names or STORIES:
        with tempfile.TemporaryDirectory(prefix="valley-film-") as work:
            render(engine, Path(work), name, args.remix)
            encode(Path(work), name, args.remix)


if __name__ == "__main__":
    main()
