"""手动导出祥周镇网页版。打包和启动桌面版请使用仓库根目录的 python build.py。"""
import argparse
import shutil
import subprocess
import sys

from valley import LICENSES, OUT, PROJECT, ROOT, find_godot, invoke, prepare


def export_web(engine):
    path = OUT / "web" / "index.html"
    path.parent.mkdir(exist_ok=True, parents=True)
    invoke(engine, PROJECT, "--export-release", "Web", path)
    for source in LICENSES:
        shutil.copy2(PROJECT / "art" / source, path.parent / source)
    for ext in (".js", ".pck", ".wasm"):
        if not path.with_suffix(ext).is_file():
            raise SystemExit(f"网页缺少 {ext} 资源")
    html = path.read_text(encoding="utf-8").replace('lang="en"', 'lang="zh-CN"')
    html = html.replace("Your browser does not support the canvas tag.", "请用支持画布的浏览器打开。")
    html = html.replace("Your browser does not support JavaScript.", "请在浏览器中开启 JavaScript。")
    template = 'const engine = new Engine(GODOT_CONFIG);'
    if template not in html or 'engine.startGame({' not in html:
        raise SystemExit("Godot 网页模板有变化，无法挂接本地存档")
    adapter = (PROJECT / "web/save.js").read_text(encoding="utf-8")
    start = """const recordsReady = prepareValleyStorage(GODOT_CONFIG);
const engine = new Engine(GODOT_CONFIG);
async function startValleyGame(options) {
    await recordsReady;
    return engine.startGame(options);
}"""
    html = html.replace("engine.startGame({", "startValleyGame({")
    html = html.replace(template, adapter + "\n" + start)
    path.write_text(html, encoding="utf-8")
    # 内嵌页不支持 Service Worker。Godot 4.8 即使关闭 PWA 也会尝试注册更新回调。
    runtime = path.with_suffix(".js")
    code = runtime.read_text(encoding="utf-8")
    callback = "function _godot_js_pwa_cb(p_update_cb){"
    if callback in code:
        code = code.replace(callback, callback + "if(globalThis.valleyRecords)return;", 1)
        runtime.write_text(code, encoding="utf-8")
    print(path.relative_to(ROOT), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", choices=["Web"], help="显式导出网页试玩版")
    parser.add_argument("--test-only", action="store_true", help="只运行测试，不导出")
    parser.add_argument("--test", action="store_true", help="导出前运行测试")
    options = parser.parse_args()
    if not options.test_only and not options.target:
        parser.error("网页导出请加 --target Web，桌面版请用 python build.py")
    engine = find_godot()
    prepare(engine, PROJECT, options.test_only or options.test)
    if not options.test_only:
        export_web(engine)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        sys.exit(f"导出失败：{error}")
