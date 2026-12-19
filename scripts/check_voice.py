"""按台词清单逐条检查离线语音是否齐全、可解码、响度一致，并给出起音时差。"""
import argparse
from array import array
import csv
import hashlib
import json
import math
import re
import subprocess

from voice import MANIFEST, MODEL, OUT, SOURCE, VOICE


def measure(file):
    samples = array("h")
    samples.frombytes(subprocess.check_output(["ffmpeg", "-nostdin", "-loglevel", "error", "-i",
        str(file), "-ar", "16000", "-ac", "1", "-f", "s16le", "-"], timeout=20))
    peak = max(map(abs, samples)) / 32768
    voiced = [i for i in range(0, len(samples), 160)
              if max(map(abs, samples[i:i+160])) >= 330]
    if not voiced or not peak:
        raise ValueError(f"空音频 {file.name}")
    meter = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(file), "-af",
        "ebur128=framelog=verbose", "-f", "null", "-"], check=True, capture_output=True, timeout=30)
    lufs = float(re.findall(rb"I:\s+(-?\d+\.\d+) LUFS", meter.stderr)[-1])
    return round(len(samples) / 16000, 3), round(20 * math.log10(peak), 2), lufs, voiced[0] // 16


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report")
    args = parser.parse_args()
    lines = dict(re.findall(r'"([a-z0-9_]+)":"([^"]+)"', SOURCE.read_text(encoding="utf-8")))
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    is_same = lines.keys() == manifest.keys() == {p.stem for p in OUT.glob("*.mp3")}
    if not is_same:
        raise SystemExit("台词、指纹和语音清单不一致")
    issues = []
    rows = []
    for key, sentence in lines.items():
        file = OUT / (key+".mp3")
        fingerprint = hashlib.sha256((MODEL+VOICE+"0.97"+sentence).encode()).hexdigest()
        if manifest[key] != {"source": fingerprint, "sha256": hashlib.sha256(file.read_bytes()).hexdigest()}:
            issues.append(f"台词或文件已变更 {key}")
        seconds, peak, lufs, start = measure(file)
        if peak >= -0.1 or abs(lufs + 19) > 1.7 or start > 165 or not 0.6 < seconds < 9:
            issues.append(f"检查 {key} 峰值 {peak} dBFS, 响度 {lufs} LUFS, 起音 {start} ms, 时长 {seconds}s")
        rows.append((key, sentence, seconds, peak, lufs, start))
    with open(args.report, "w", encoding="utf-8-sig", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["编号", "字幕", "时长（秒）", "峰值 dBFS", "响度 LUFS", "起音（毫秒）"])
        writer.writerows(rows)
    print(len(rows), "条，合计", round(sum(row[2] for row in rows), 2), "秒，最大起音延迟",
          max(row[-1] for row in rows), "毫秒。响度区间", min(row[4] for row in rows), max(row[4] for row in rows))
    if issues:
        raise SystemExit("\n".join(issues))


if __name__ == "__main__":
    main()
