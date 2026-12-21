"""祥周镇的桌面和网页导出共用同一套 Godot 工具。"""
import configparser
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "godot"
OUT = ROOT / "release" / "valley"
LICENSES = ("OFL.txt", "GODOT.txt")
TESTS = ("assets", "routes", "rooms", "navigation", "combat", "abilities", "checkpoints", "growth", "guardians",
         "controls", "teaching", "narration", "journey", "expedition", "encounters", "chapters", "expeditionui", "fieldplay", "ledger", "valley", "hands", "seamless", "errands", "family")


def find_godot():
    override = os.environ.get("GODOT")
    if override:
        path = Path(override).expanduser()
        if path.suffix == ".app":
            path /= "Contents/MacOS/Godot"
        if path.is_file() and os.access(path, os.X_OK):
            return path.resolve()
        found = shutil.which(str(path))
        if not found:
            raise RuntimeError(f"GODOT 指向的程序不可执行：{path}")
        return Path(found).resolve()

    for name in ("godot4", "godot"):
        found = shutil.which(name)
        if found:
            return Path(found).resolve()
    folders = [Path.home() / "Tools/Godot"]
    if sys.platform == "darwin":
        folders.extend([Path("/Applications"), Path.home() / "Applications"])
        patterns = ["Godot.app/Contents/MacOS/Godot"]
    elif sys.platform == "win32":
        for key in ("LOCALAPPDATA", "ProgramFiles"):
            if os.getenv(key):
                folders.append(Path(os.environ[key]) / ("Programs/Godot" if key == "LOCALAPPDATA" else "Godot"))
        patterns = ["Godot.exe", "Godot_v4*.console.exe", "Godot_v4*.exe"]
    else:
        patterns = ["godot4", "godot", "Godot_v4*linux*"]
    for folder in folders:
        for pattern in patterns:
            for path in sorted(folder.glob(pattern), reverse=True):
                if path.is_file() and os.access(path, os.X_OK):
                    return path.resolve()
    raise RuntimeError("找不到 Godot 4.8，请将引擎加入 PATH 或用 GODOT 指定可执行文件。")


def invoke(engine, project, *args, test=None):
    # Windows 图形版有时只写日志。引擎的退出码也不能单独证明脚本已跑完。
    with tempfile.TemporaryDirectory(prefix="valley-log-") as tmp:
        log = Path(tmp) / "godot.log"
        result = subprocess.run(
            [engine, "--headless", "--path", project, "--log-file", log, *args],
            cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            timeout=1800 if args[0] == "--import" else 600,
            text=True, encoding="utf-8", errors="replace",
        )
        output = result.stdout
        if log.is_file():
            recorded = log.read_text(encoding="utf-8", errors="replace")
            if not output.strip() or ("ERROR:" in recorded and "ERROR:" not in output):
                output = recorded
            elif test and "checks, " not in output:
                output += "\n" + recorded
    if result.returncode or "ERROR:" in output:
        hint = "，请检查对应版本的导出模板和预设" if args[0] == "--export-release" else ""
        raise RuntimeError(f"Godot 执行 {args[0]} 失败{hint}\n{output.strip()}")
    if test:
        match = re.search(rf"^{test.title()}: ([1-9]\d*) checks, 0 failures\s*$", output, re.M)
        if not match:
            raise RuntimeError(f"{test} 没有通过或没有跑完\n{output.strip()}")
        print(match.group(0).rstrip(), flush=True)
    for warning in dict.fromkeys(line for line in output.splitlines() if "WARNING:" in line):
        print(warning, flush=True)


def prepare(engine, project, is_testing):
    print("正在导入祥周镇资源…", flush=True)
    invoke(engine, project, "--import")
    if is_testing:
        for name in TESTS:
            invoke(engine, project, "-s", f"res://tests/{name}.gd", test=name)


def _stage_hd_textures(path):
    # 首次压缩整座镇子的两套显存贴图耗时较长。只带上已完成的贴图和 Godot 的校验文件，
    # 不带编辑器状态。新工程仍执行 --import，由引擎检查原图和生成文件的内容。
    cache = PROJECT / ".godot/imported"
    if not cache.is_dir():
        return
    destination = path / ".godot/imported"
    for folder in ("rooms", "facades"):
        for image in (path / "art" / folder).glob("*.webp"):
            settings = image.with_suffix(".webp.import")
            if not settings.is_file():
                continue
            newer = max(image.stat().st_mtime_ns, settings.stat().st_mtime_ns)
            metadata = settings.read_text(encoding="utf-8")
            for index in cache.glob(image.name + "-*.md5"):
                if index.stat().st_mtime_ns < newer:
                    continue
                textures = [index.with_suffix(s) for s in (".bptc.ctex", ".astc.ctex")]
                if any(f.name not in metadata or not f.is_file() for f in textures):
                    continue
                destination.mkdir(parents=True, exist_ok=True)
                for source in [*textures, index]:
                    shutil.copy2(source, destination)


def stage_project(path, target, arch):
    # 在副本中只启用本机预设，不覆盖用户在编辑器里选的架构或导出目录。
    shutil.copytree(PROJECT, path, ignore=shutil.ignore_patterns(".godot", "*.tmp", ".DS_Store"))
    _stage_hd_textures(path)
    presets = path / "export_presets.cfg"
    config = configparser.ConfigParser(interpolation=None)
    config.read(presets, encoding="utf-8")
    section = next((key for key in config if config[key].get("name") == f'"{target}"'), None)
    if not section:
        raise RuntimeError(f"找不到 Godot 导出预设 {target}")
    options = dict(config[section + ".options"])
    options["binary_format/architecture"] = '"arm64"' if arch == "arm64" else '"x86_64"'
    native = configparser.ConfigParser(interpolation=None)
    native["preset.0"] = dict(config[section])
    native["preset.0.options"] = options
    with presets.open("w", encoding="utf-8") as stream:
        native.write(stream, space_around_delimiters=False)
