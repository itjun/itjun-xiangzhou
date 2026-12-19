"""为游戏内文字制作字体子集。用 --check 检查已打包的子集。"""
from argparse import ArgumentParser
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

PROJECT = Path(__file__).resolve().parents[1] / "godot"
OUTPUT = PROJECT / "art/story.ttf"
NAMES = {1: "Valley Story", 2: "Regular", 3: "Valley Story Regular",
         4: "Valley Story Regular", 6: "ValleyStory-Regular"}


def characters():
    codes = set(range(32, 127))
    for folder in ["game", "ui"]:
        for path in (PROJECT / folder).rglob("*.gd"):
            codes.update(ord(c) for c in path.read_text(encoding="utf-8") if ord(c) >= 0x80)
    return codes


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--source", type=Path,
                        default=Path.home() / "Library/Fonts/LXGWWenKai-Medium.ttf")
    args = parser.parse_args()
    codes = characters()
    if not args.check:
        font = TTFont(args.source, recalcTimestamp=False)
        options = subset.Options()
        options.name_IDs = [0, 1, 2, 3, 4, 5, 6]
        options.name_languages = [0x409]
        builder = subset.Subsetter(options)
        builder.populate(unicodes=codes)
        builder.subset(font)
        names = font["name"]
        for index, value in NAMES.items():
            names.removeNames(nameID=index)
            names.setName(value, index, 3, 1, 0x409)
            names.setName(value, index, 1, 0, 0)
        font.save(OUTPUT)
    actual = TTFont(OUTPUT).getBestCmap()
    missing = sorted(codes - set(actual))
    if missing:
        raise SystemExit("字体缺字 " + "".join(map(chr, missing)))
    print("游戏文字覆盖", len(codes), "个字符")


if __name__ == "__main__":
    main()
