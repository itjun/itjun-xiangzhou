"""按说话人的音色制作离线片段。默认只列出变更。密钥通过标准输入传入。"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "godot/sound/guide"
SOURCE = ROOT / "godot/game/lines.gd"
MANIFEST = ROOT / "scripts/voice-manifest.json"
MODEL = "speech-2.8-hd"
GUIDE = ("Chinese (Mandarin)_Warm_Girl", 0.97, 0)
KEEPER = ("audiobook_male_2", 0.91, -2)
HEROES = [
    ("female-shaonv", 1.0, 1),
    ("male-qn-jingying", 0.94, -1),
    ("female-chengshu", 0.97, 0),
    ("lovely_girl", 0.99, 0),
]
ENDPOINT = "https://api.minimax.cn/v1/t2a_v2"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def speaker(name):
    if name == "keeper" or name.startswith(("story", "ending")):
        return KEEPER
    if name.startswith(("choose", "skill", "learn", "cheer_")):
        return HEROES[int(name[-1])]
    return GUIDE


def source_hash(name, text):
    voice, speed, pitch = speaker(name)
    # 兼容已验收的精灵录音，角色改变音高时必须重新生成。
    config = MODEL + voice + str(speed) + (f":{pitch}:" if pitch else "")
    return hashlib.sha256((config + text).encode()).hexdigest()


def request(name, text, key):
    voice, speed, pitch = speaker(name)
    settings = {"voice_id": voice, "speed": speed, "vol": 1, "pitch": pitch}
    body = {"model": MODEL, "text": text, "voice_setting": settings,
            "audio_setting": {"sample_rate": 32000, "bitrate": 128000, "format": "mp3", "channel": 1},
            "stream": False}
    req = urllib.request.Request(ENDPOINT, data=json.dumps(body).encode(), headers={
        "Authorization": "Bearer " + key, "Content-Type": "application/json"})
    for delay in (0, 15, 45):
        time.sleep(delay)
        try:
            with urllib.request.build_opener(NoRedirect()).open(req, timeout=60) as response:
                data = json.load(response)
        except urllib.error.HTTPError as error:
            if error.code == 429:
                continue
            raise ValueError("MiniMax HTTP " + str(error.code)) from None
        except (urllib.error.URLError, TimeoutError, OSError):
            raise ValueError("请求结果未知，暂停生成并核对用量") from None
        code = data["base_resp"]["status_code"]
        if code == 1002:
            continue
        if code:
            raise ValueError("MiniMax 状态码 " + str(code))
        return bytes.fromhex(data["data"]["audio"])
    raise ValueError("MiniMax 限流，稍后再生成剩余片段")


def encode(audio):
    args = ["ffmpeg", "-loglevel", "error", "-i", "pipe:0", "-af",
            "silenceremove=start_periods=1:start_silence=0.045:start_duration=0.006:start_threshold=-50dB,loudnorm=I=-19:TP=-2:LRA=11", "-ar", "32000", "-ac", "1",
            "-c:a", "libmp3lame", "-b:a", "160k", "-f", "mp3", "pipe:1"]
    return subprocess.run(args, input=audio, capture_output=True, check=True, timeout=20).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--generate", action="store_true", help="仅生成新增或改过的台词")
    parser.add_argument("ids", nargs="*")
    args = parser.parse_args()
    lines = dict(re.findall(r'"([a-z0-9_]+)":"([^"]+)"', SOURCE.read_text(encoding="utf-8")))
    if set(args.ids) - lines.keys():
        raise ValueError("未知台词编号")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    todo = {}
    for name in args.ids or lines:
        text = lines[name]
        fingerprint = source_hash(name, text)
        path = OUT / (name + ".mp3")
        entry = manifest.get(name, {})
        if entry.get("source") == fingerprint and path.is_file() and entry.get("sha256") == hashlib.sha256(path.read_bytes()).hexdigest():
            continue
        todo[name] = (text, fingerprint, path)
    print("待生成", len(todo), "条，共", sum(len(t[0]) for t in todo.values()), "字", flush=True)
    if not args.generate or not todo:
        return
    key = sys.stdin.readline().strip()
    if not key or key.startswith("{{") or len(key)<24:
        raise ValueError("未设置语音密钥")
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (text, fingerprint, path) in todo.items():
        audio = encode(request(name, text, key))
        if not 5600 < len(audio) < 192000:
            raise ValueError("时长异常 " + name)
        path.write_bytes(audio)
        manifest[name] = {"source": fingerprint, "sha256": hashlib.sha256(audio).hexdigest()}
        tmp = MANIFEST.with_suffix(".tmp")
        tmp.write_text(json.dumps(manifest, indent=2, sort_keys=True)+"\n", encoding="utf-8")
        tmp.replace(MANIFEST)
        print(name, round(len(audio)/20000, 2), flush=True)
        time.sleep(0.7)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
