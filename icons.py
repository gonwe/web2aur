#!/usr/bin/env python3
"""生成 Tauri 图标（32/128/128@2x + .ico/.icns 占位）。

用法:
  icons.py --icon <png> --out <dir>        # 从 PNG 缩放生成
  icons.py --letter <字> --out <dir>        # 生成占位图标（首字母）
"""
import argparse
import os
import shutil
from PIL import Image, ImageDraw, ImageFont

CJK_FONT_CANDIDATES = [
    "/usr/share/fonts/adobe-source-han-sans/SourceHanSansCN-Bold.otf",
    "/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/wqy-zenhei/wqy-zenhei.ttc",
]


def load_cjk_font(size):
    for path in CJK_FONT_CANDIDATES:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


def letter_icon(letter, size):
    img = Image.new("RGBA", (size, size), (79, 70, 229, 255))  # indigo
    draw = ImageDraw.Draw(img)
    font = load_cjk_font(int(size * 0.65))
    bbox = draw.textbbox((0, 0), letter, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.text(((size - tw) / 2, (size - th) / 2 - bbox[1]), letter,
              fill="white", font=font)
    return img


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--icon", help="源 PNG 路径")
    parser.add_argument("--letter", help="占位图标首字母")
    parser.add_argument("--out", required=True, help="输出目录")
    args = parser.parse_args()

    os.makedirs(args.out, exist_ok=True)

    if args.icon:
        img = Image.open(args.icon).convert("RGBA")
    elif args.letter:
        img = letter_icon(args.letter[0], 256)
    else:
        raise SystemExit("需要 --icon 或 --letter")

    sizes = {
        "32x32.png": 32,
        "128x128.png": 128,
        "128x128@2x.png": 256,
    }
    for name, size in sizes.items():
        img.resize((size, size), Image.LANCZOS).save(os.path.join(args.out, name))

    # .ico / .icns 占位（Tauri Linux 构建不要求，保持兼容）
    img.resize((128, 128), Image.LANCZOS).save(os.path.join(args.out, "icon.ico"))
    shutil.copy(os.path.join(args.out, "128x128.png"), os.path.join(args.out, "icon.icns"))

    # 主 icon.png（tauri 必需）
    img.resize((128, 128), Image.LANCZOS).save(os.path.join(args.out, "icon.png"))

    print(f"图标生成完成: {args.out}")


if __name__ == "__main__":
    main()
