#!/usr/bin/env python3
"""用 Godot 打包、安装并启动本机版《祥周镇：右江河谷》。"""
import argparse
import json
import os
from pathlib import Path
import platform
import plistlib
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import zipfile

from scripts import valley

APP_ID = "com.itjun.fourbridges"
MAC_APP = "祥周镇.app"
OLD_MAC_APP = "苹果镇.app"
PROGRAM = "FourBridges"
SYSTEMS = {"darwin": "macOS", "win32": "Windows", "linux": "Linux"}


def host_arch():
    machine = platform.machine().lower()
    if machine in ("arm64", "aarch64"):
        return "arm64"
    # Rosetta 和 Windows 的 x64 仿真会让 Python 报出进程架构。
    if sys.platform == "darwin":
        try:
            if subprocess.check_output(["sysctl", "-n", "hw.optional.arm64"], text=True,
                                       stderr=subprocess.DEVNULL, timeout=10).strip() == "1":
                return "arm64"
        except (OSError, subprocess.CalledProcessError):
            pass  # Intel Mac 上没有这个 sysctl。
    elif sys.platform == "win32":
        reported = os.getenv("PROCESSOR_ARCHITEW6432") or os.getenv("PROCESSOR_ARCHITECTURE", "")
        if reported.lower() in ("arm64", "aarch64"):
            return "arm64"
        try:
            architecture = powershell("[System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()")
        except (OSError, subprocess.CalledProcessError):
            architecture = machine
        if architecture.strip().lower() == "arm64":
            return "arm64"
    if machine in ("amd64", "x86_64", "x64"):
        return "x64"
    raise RuntimeError(f"暂不支持这块芯片：{machine}")


def powershell(script):
    return subprocess.check_output([
        "powershell.exe", "-NoProfile", "-NonInteractive", "-Command",
        "[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new(); " + script,
    ], text=True, encoding="utf-8-sig", timeout=20)


def install_path(target):
    if target == "macOS":
        system = Path("/Applications")
        local = Path.home() / "Applications"
        # 已经装过时更新原位置，避免出现两个同名入口。
        for parent in (system, local):
            if (parent / MAC_APP).exists() or (parent / OLD_MAC_APP).exists():
                return parent / MAC_APP
        return (system if os.access(system, os.W_OK) else local) / MAC_APP
    if target == "Windows":
        if not os.getenv("LOCALAPPDATA"):
            raise RuntimeError("未找到 Windows 当前用户的 LOCALAPPDATA 目录")
        return Path(os.environ["LOCALAPPDATA"]) / "Programs" / PROGRAM
    return Path.home() / ".local" / "opt" / PROGRAM


def binary_name(target, arch):
    if target == "macOS":
        return MAC_APP
    if target == "Windows":
        return PROGRAM + ".exe"
    return PROGRAM + (".arm64" if arch == "arm64" else ".x86_64")


def executable(folder, target, arch):
    if folder.is_symlink():
        raise RuntimeError(f"不能替换符号链接：{folder}")
    if target == "macOS":
        with (folder / "Contents/Info.plist").open("rb") as stream:
            info = plistlib.load(stream)
        if info.get("CFBundleIdentifier") != APP_ID:
            raise RuntimeError(f"同名应用不属于祥周镇，已停止：{folder}")
        name = info.get("CFBundleExecutable")
        if not isinstance(name, str) or not name or Path(name).name != name:
            raise RuntimeError("应用中的程序路径无效")
        program = folder / "Contents/MacOS" / name
        pack = folder / "Contents/Resources" / (program.name + ".pck")
    else:
        marker = folder / ".fourbridges"
        if not marker.is_file() or marker.read_text(encoding="utf-8") != APP_ID:
            raise RuntimeError(f"无法确认此目录是祥周镇，已停止：{folder}")
        program = folder / binary_name(target, arch)
        pack = program.with_suffix(".pck")
    for file in (program, pack):
        if file.is_symlink() or not file.is_file() or not file.stat().st_size:
            raise RuntimeError(f"游戏文件缺失或无效：{file}")
    return program


def export_native(engine, project, directory, target, arch):
    directory.mkdir()
    path = directory / binary_name(target, arch)
    print(f"正在导出 {target} {arch}…", flush=True)
    valley.invoke(engine, project, "--export-release", target, path)
    for filename in valley.LICENSES:
        shutil.copy2(project / "art" / filename, directory / filename)
    if target == "macOS":
        program = executable(path, target, arch)
        actual = subprocess.check_output(["/usr/bin/lipo", "-archs", program], text=True, timeout=20).strip()
        expected = "arm64" if arch == "arm64" else "x86_64"
        if actual != expected:
            raise RuntimeError(f"导出芯片应为 {expected}，实际为 {actual}")
        subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", path], check=True, timeout=60)
        return path
    (directory / ".fourbridges").write_text(APP_ID, encoding="utf-8")
    program = executable(directory, target, arch)
    if target == "Linux":
        program.chmod(0o755)
    return directory


def archive_package(directory, target, arch):
    name = directory.parent / f"{PROGRAM}-{target}-{arch}"
    if target == "Linux":
        # tar 保留 Linux 的可执行位。
        return Path(shutil.make_archive(str(name), "gztar", directory.parent, directory.name))
    root, base = (directory, ".") if target == "macOS" else (directory.parent, directory.name)
    archive = Path(shutil.make_archive(str(name), "zip", root, base))
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise RuntimeError("压缩包校验失败")
    return archive


def running_pids(program, target):
    # 只找安装位置完全吻合的进程，不匹配命令行参数、编辑器或别的应用。
    if target == "Windows":
        output = powershell(
            "Get-Process | Where-Object { $_.ProcessName -eq 'FourBridges' } | "
            "Select-Object Id,Path | ConvertTo-Json -Compress"
        )
        rows = json.loads(output.strip() or "[]")
        if isinstance(rows, dict):
            rows = [rows]
        return {int(row["Id"]) for row in rows if (row.get("Path") or "").casefold() == str(program).casefold()}
    if target == "macOS":
        output = subprocess.check_output(["/bin/ps", "-axww", "-o", "pid=,comm="], text=True, timeout=10)
        pids = set()
        for line in output.splitlines():
            pid, _, path = line.strip().partition(" ")
            if pid.isdigit() and path.strip() == str(program):
                pids.add(int(pid))
        return pids
    pids = set()
    for link in Path("/proc").glob("[0-9]*/exe"):
        try:
            if os.readlink(link) == str(program):
                pids.add(int(link.parent.name))
        except (FileNotFoundError, PermissionError):
            continue
    return pids


def stop_running(program, target):
    pids = running_pids(program, target)
    if not pids:
        return
    print("正在关闭已安装的祥周镇…", flush=True)
    for pid in pids:
        if target == "macOS":
            # 发送正常的退出请求，让游戏有机会保存当前检查点。
            script = """ObjC.import('AppKit');
function run(args) {
    const app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(Number(args[0]));
    if (app && ObjC.unwrap(app.bundleIdentifier) === args[1] && ObjC.unwrap(app.executableURL.path) === args[2]) {
        app.terminate;
    }
}"""
            subprocess.run(["/usr/bin/osascript", "-l", "JavaScript", "-e", script, str(pid), APP_ID, program],
                           check=True, timeout=10)
        elif target == "Windows":
            quoted = str(program).replace("'", "''")
            powershell(f"$p=Get-Process -Id {pid} -ErrorAction SilentlyContinue; "
                       f"if ($p.Path -eq '{quoted}') {{ $null=$p.CloseMainWindow() }}")
        else:
            try:
                os.kill(pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
    deadline = time.monotonic() + 15
    while running_pids(program, target):
        if time.monotonic() >= deadline:
            raise RuntimeError("祥周镇尚未退出，请先在游戏中保存并关闭，再打包。")
        time.sleep(0.3)


def launch(program, target):
    if target == "macOS":
        subprocess.run(["/usr/bin/open", program.parents[2]], check=True, timeout=20)
        deadline = time.monotonic() + 12
        while not running_pids(program, target):
            if time.monotonic() >= deadline:
                raise RuntimeError("打开应用后未发现祥周镇进程")
            time.sleep(0.25)
        time.sleep(1)
        if not running_pids(program, target):
            raise RuntimeError("祥周镇启动后意外退出")
    else:
        process = subprocess.Popen([program], cwd=program.parent, start_new_session=True)
        try:
            code = process.wait(timeout=1.5)
        except subprocess.TimeoutExpired:
            return
        raise RuntimeError(f"祥周镇启动后意外退出，退出码 {code}")


def install(source, destination, target, arch, is_launch):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".fourbridges-", dir=destination.parent) as tmp:
        staged = Path(tmp) / destination.name
        previous = Path(tmp) / "previous"
        shutil.copytree(source, staged)
        executable(staged, target, arch)
        if target == "macOS":
            subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", staged],
                           check=True, timeout=60)
        old = destination.with_name(OLD_MAC_APP)
        is_renamed = target == "macOS" and old.exists()
        if is_renamed:
            stop_running(executable(old, target, arch), target)
        if destination.exists() or destination.is_symlink():
            stop_running(executable(destination, target, arch), target)
            destination.rename(previous)
        try:
            staged.rename(destination)
            program = executable(destination, target, arch)
            if is_launch:
                launch(program, target)
        except BaseException:
            if not staged.exists() and destination.exists():
                destination.rename(staged)
            if previous.exists():
                previous.rename(destination)
            raise
        if is_renamed:
            shutil.rmtree(old)


def argument_parser():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--no-launch", action="store_true", help="只打包并安装，不启动游戏")
    tests = parser.add_mutually_exclusive_group()
    tests.add_argument("--test", action="store_true", help="打包前跑全部 Godot 游戏测试")
    tests.add_argument("--test-only", action="store_true", help="只跑 Godot 游戏测试，不打包、安装或启动")
    return parser


def main(argv=None):
    args = argument_parser().parse_args(argv)
    target = SYSTEMS.get(sys.platform)
    if not target:
        raise RuntimeError(f"不支持的系统 {sys.platform}，目前支持 macOS、Windows 和 Linux。")
    arch = host_arch()
    engine = valley.find_godot()
    if args.test_only:
        valley.prepare(engine, valley.PROJECT, True)
        return

    print(f"本次只打包 {target} {arch}，使用 {engine}", flush=True)
    destination = install_path(target)
    valley.OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".build-", dir=valley.OUT) as tmp:
        project = Path(tmp) / "project"
        folder = Path(tmp) / PROGRAM
        valley.stage_project(project, target, arch)
        valley.prepare(engine, project, args.test)
        source = export_native(engine, project, folder, target, arch)
        archive = archive_package(folder, target, arch)
        package = archive.replace(valley.OUT / archive.name)
        print(f"已打包 {package}", flush=True)
        install(source, destination, target, arch, not args.no_launch)
        print(f"已安装{'' if args.no_launch else '并启动'} {destination}", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        sys.exit(f"构建失败：{error}")
