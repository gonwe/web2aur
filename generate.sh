#!/usr/bin/env bash
# tauri-aur-scaffold — 从任意网站生成 Tauri 桌面封装 + AUR 包配置
#
# 用法:
#   ./generate.sh --name <应用名> --url <网站URL> [选项]
#
# 必选:
#   --name NAME        应用名（如 豆包）
#   --url URL          要封装的网站 URL（如 https://www.doubao.com/chat/）
#
# 可选:
#   --icon PATH        应用图标（PNG），--icon auto 从网站 favicon 抓取，缺省用占位图标
#   --paste            启用剪贴板图片粘贴支持（WebKitGTK 修复）
#   --hide-text TEXT   隐藏网页上文本完全等于该值的按钮（如 "下载豆包电脑版"）
#   --maintainer STR   AUR 维护者（默认从 git config 读取）
#   --slug STR         pkgname/目录名 slug（默认由 --name 转换；中文名需手动指定）
#   --version VER      初始版本号（默认 0.1.0）
#   --out DIR          输出目录（默认 ./dist）
#   --force            允许清空并重建已存在的输出目录
#   --help             显示帮助
#
# 示例:
#   ./generate.sh --name 豆包 --slug doubao --url https://www.doubao.com/chat/ \
#       --paste --hide-text "下载豆包电脑版" \
#       --icon ~/doubao.png
#
# 生成物:
#   <out>/<slug>/          完整 Tauri 项目（可直接 cargo tauri build）
#   <out>/<slug>/PKGBUILD  AUR 包配置
#   <out>/<slug>/.SRCINFO  AUR 元数据
#   <out>/<slug>/release.sh 打包发布辅助脚本

set -euo pipefail

# ---- 参数解析 ----
NAME=""
URL=""
ICON=""
ENABLE_PASTE=0
HIDE_TEXT=""
MAINTAINER="$(git config user.name 2>/dev/null || true) <$(git config user.email 2>/dev/null || true)>"
OUT_DIR="./dist"
FORCE=0
SLUG_ARG=""
VERSION="0.1.0"

usage() {
    sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --name|--url|--icon|--hide-text|--maintainer|--slug|--version|--out)
            if [[ $# -lt 2 || "$2" == --* ]]; then
                echo "缺少参数值: $1" >&2; exit 2
            fi ;;
    esac
    case "$1" in
        --name) NAME="$2"; shift 2 ;;
        --url) URL="$2"; shift 2 ;;
        --icon) ICON="$2"; shift 2 ;;
        --paste) ENABLE_PASTE=1; shift ;;
        --hide-text) HIDE_TEXT="$2"; shift 2 ;;
        --maintainer) MAINTAINER="$2"; shift 2 ;;
        --slug) SLUG_ARG="$2"; shift 2 ;;
        --version) VERSION="$2"; shift 2 ;;
        --out) OUT_DIR="$2"; shift 2 ;;
        --force) FORCE=1; shift ;;
        --help|-h) usage ;;
        *) echo "未知参数: $1" >&2; exit 2 ;;
    esac
done

if [[ -z "$NAME" || -z "$URL" ]]; then
    echo "错误: --name 和 --url 必填"
    exit 2
fi

# ---- 参数校验 ----
if [[ ! "$URL" =~ ^https?://[^/[:space:]]+ ]]; then
    echo "错误: --url 必须是 http(s) URL: $URL"
    exit 1
fi
if [[ "$ENABLE_PASTE" == 1 && "$URL" != https://* ]]; then
    echo "错误: --paste 仅允许 HTTPS 页面" >&2; exit 2
fi
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "错误: --version 必须是 semver 格式（如 0.1.0）: $VERSION"
    exit 1
fi

# ---- 变量派生 ----
# slug: 小写、空格转中划线；中文名无法自动转拼音，用 --slug 显式指定
clean_slug() {
    local s
    s="$(echo "$1" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9-' '-')"
    s="${s#-}"; s="${s%-}"          # 去首尾中划线
    s="$(echo "$s" | sed 's/-\{2,\}/-/g')"  # 合并连续中划线
    echo "$s"
}
if [[ -n "$SLUG_ARG" ]]; then
    SLUG="$(clean_slug "$SLUG_ARG")"
    if [[ -z "$SLUG" ]]; then
        echo "错误: --slug 无法生成合法名称" >&2; exit 2
    fi
else
    SLUG="$(clean_slug "$NAME")"
    if [[ -z "$SLUG" ]]; then
        echo "错误: --name 无法生成合法 slug（非 ASCII 名），请用 --slug 指定，如 --slug doubao"
        exit 1
    fi
fi
# ASCII 应用名（窗口标题用原名，productName 用 slug 或原名）
IDENTIFIER="com.${SLUG}.desktop"
PKGNAME="${SLUG}-desktop-bin"
BINNAME="${SLUG}-desktop"

# URL 域名（capability remote 白名单用）
DOMAIN="$(echo "$URL" | sed -E 's#^https?://([^/]+).*#\1#')"

echo "==> 生成: ${NAME} (${SLUG}) v${VERSION}"
echo "    URL:       ${URL}"
echo "    pkgname:   ${PKGNAME}"
echo "    identifier:${IDENTIFIER}"
echo "    domain:    ${DOMAIN}"

TEMPLATE_DIR="$(cd "$(dirname "$0")" && pwd)/templates"
OUT="${OUT_DIR}/${SLUG}"

# Never follow a symlink or silently destroy an existing project.
if [[ -L "$OUT" ]]; then
    echo "错误: 输出目录是符号链接: $OUT" >&2; exit 2
fi
if [[ -e "$OUT" ]]; then
    if [[ "$FORCE" != 1 || ! -d "$OUT" ]]; then
        echo "错误: 输出目录已存在: $OUT（确认后使用 --force）" >&2; exit 2
    fi
    echo "警告: --force 已指定，清空旧输出: $OUT"
    rm -rf -- "$OUT"
fi
mkdir -p "$OUT"/src-tauri/{src,capabilities,icons}

# ---- 1. Cargo.toml ----
if [[ $ENABLE_PASTE -eq 1 ]]; then
    PASTE_DEPS='arboard = "3"
base64 = "0.22"'
else
    PASTE_DEPS=''
fi

cat > "$OUT/src-tauri/Cargo.toml" << EOF
[package]
name = "${SLUG}-desktop"
version = "${VERSION}"
description = "Unofficial ${NAME} desktop wrapper for Linux, built with Tauri"
authors = ["$(echo "$MAINTAINER" | sed 's/ <.*//')"]
edition = "2021"
license = "MIT"
repository = ""

[build-dependencies]
tauri-build = { version = "2", features = [] }

[dependencies]
tauri = { version = "2", features = [] }
serde = { version = "1", features = ["derive"] }
serde_json = "1"
$(echo "$PASTE_DEPS" | sed 's/^/    /')

[profile.release]
panic = "abort"
codegen-units = 1
lto = true
opt-level = "s"
strip = true
EOF

# ---- 2. build.rs ----
# 剪贴板粘贴需要 ACL 授权；无 paste 时普通 build 即可
if [[ $ENABLE_PASTE -eq 1 ]]; then
    cat > "$OUT/src-tauri/build.rs" << 'EOF'
fn main() {
    tauri_build::try_build(
        tauri_build::Attributes::new().app_manifest(
            tauri_build::AppManifest::new().commands(&["get_clipboard_image"]),
        ),
    )
    .expect("failed to run tauri-build");
}
EOF
else
    cat > "$OUT/src-tauri/build.rs" << 'EOF'
fn main() {
    tauri_build::build()
}
EOF
fi

# ---- 3. tauri.conf.json ----
cat > "$OUT/src-tauri/tauri.conf.json" << EOF
{
  "\$schema": "https://raw.githubusercontent.com/nicedoc/schemas/main/tauri/config.schema.json",
  "productName": "${NAME}",
  "version": "${VERSION}",
  "identifier": "${IDENTIFIER}",
  "build": {
    "frontendDist": "../dist",
    "devUrl": "${URL}"
  },
  "app": {
    "windows": [],
    "security": { "csp": null }
  },
  "bundle": {
    "active": true,
    "targets": ["deb"],
    "icon": [
      "icons/32x32.png",
      "icons/128x128.png",
      "icons/128x128@2x.png"
    ]
  }
}
EOF

# ---- 4. capabilities ----
if [[ $ENABLE_PASTE -eq 1 ]]; then
    PERMS='"core:default", "allow-get-clipboard-image"'
else
    PERMS='"core:default"'
fi
cat > "$OUT/src-tauri/capabilities/default.json" << EOF
{
  "\$schema": "../gen/schemas/desktop-schema.json",
  "identifier": "default",
  "description": "Allows the ${DOMAIN} page to use the IPC capabilities of this app.",
  "windows": ["main"],
  "local": false,
  "remote": {
    "urls": ["https://${DOMAIN}/*"]
  },
  "permissions": [${PERMS}]
}
EOF

# ---- 5. main.rs（含 INIT_SCRIPT） ----
# 从模板生成，按 --paste 开关注入不同代码块
MAIN_TEMPLATE="$TEMPLATE_DIR/main.rs"
python3 - "$MAIN_TEMPLATE" "$OUT/src-tauri/src/main.rs" \
    "$NAME" "$URL" "$ENABLE_PASTE" "$HIDE_TEXT" << 'PYEOF'
import sys

tpl_path, out_path, name, url, enable_paste, hide_text = sys.argv[1:7]
enable_paste = enable_paste == "1"

src = open(tpl_path).read()

# 剪贴板图片粘贴（WebKitGTK 修复）代码块
PASTE_IMPORTS = 'use base64::{engine::general_purpose::STANDARD, Engine as _};' if enable_paste else ''

PASTE_COMMAND = '''#[derive(serde::Serialize)]
struct ClipboardImage {
    width: usize,
    height: usize,
    /// RGBA8 pixel data, base64-encoded.
    data: String,
}

/// Read the raw image from the system clipboard as RGBA8.
///
/// WebKitGTK does not deliver image data through the DOM `paste` event, so we
/// read it natively and re-inject it into the page as a synthetic paste event.
#[tauri::command]
fn get_clipboard_image() -> Result<Option<ClipboardImage>, String> {
    let mut clipboard = arboard::Clipboard::new().map_err(|e| e.to_string())?;
    match clipboard.get_image() {
        Ok(img) => Ok(Some(ClipboardImage {
            width: img.width,
            height: img.height,
            data: STANDARD.encode(img.bytes.as_ref()),
        })),
        // No image on the clipboard (e.g. plain text) — not an error.
        Err(_) => Ok(None),
    }
}''' if enable_paste else ''

PASTE_LISTENER = '''        // --- Image paste workaround for WebKitGTK ---
        // WebKitGTK drops image data from the DOM `paste` event's clipboardData.
        // Read the native clipboard via Tauri and re-inject a synthetic paste.
        if (window.__TAURI_INTERNALS__) {
            function b64ToBytes(b64) {
                var bin = atob(b64);
                var bytes = new Uint8Array(bin.length);
                for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
                return bytes;
            }

            document.addEventListener('paste', function(e) {
                if (!e.isTrusted) return;
                // If the event already carries an image, leave it alone.
                var items = e.clipboardData && e.clipboardData.items;
                if (items) {
                    for (var i = 0; i < items.length; i++) {
                        if (items[i].type && items[i].type.indexOf('image') === 0) return;
                    }
                }

                window.__TAURI_INTERNALS__.invoke('get_clipboard_image')
                    .then(function(img) {
                        if (!img) return; // no image; keep native text paste

                        var canvas = document.createElement('canvas');
                        canvas.width = img.width;
                        canvas.height = img.height;
                        var ctx = canvas.getContext('2d');
                        var rgba = new Uint8ClampedArray(b64ToBytes(img.data));
                        ctx.putImageData(new ImageData(rgba, img.width, img.height), 0, 0);

                        canvas.toBlob(function(blob) {
                            var file = new File([blob], 'clipboard.png', { type: 'image/png' });
                            var dt = new DataTransfer();
                            dt.items.add(file);

                            var evt;
                            try {
                                evt = new ClipboardEvent('paste', {
                                    clipboardData: dt, bubbles: true, cancelable: true
                                });
                            } catch (err) {
                                evt = new Event('paste', { bubbles: true, cancelable: true });
                                Object.defineProperty(evt, 'clipboardData', { value: dt });
                            }
                            e.target.dispatchEvent(evt);
                            e.preventDefault();
                        }, 'image/png');
                    })
                    .catch(function() {});
            }, true);
        }''' if enable_paste else ''

PASTE_HANDLER = '.invoke_handler(tauri::generate_handler![get_clipboard_image])' if enable_paste else ''

src = src.replace("__PASTE_IMPORTS__", PASTE_IMPORTS)
src = src.replace("__PASTE_COMMAND__", PASTE_COMMAND)
src = src.replace("__PASTE_LISTENER__", PASTE_LISTENER)
src = src.replace("__PASTE_HANDLER__", PASTE_HANDLER)
src = src.replace("__APP_NAME__", name)
src = src.replace("__APP_URL__", url)
src = src.replace("__HIDE_TEXT__", hide_text)

open(out_path, "w").write(src)
print("    main.rs 生成完成 (paste=%s)" % ("on" if enable_paste else "off"))
PYEOF

# ---- 6. dist/（Tauri build 需要 frontendDist 存在） ----
mkdir -p "$OUT/dist"
cat > "$OUT/dist/index.html" << 'EOF'
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Loading...</title></head>
<body><p>Loading...</p></body></html>
EOF

# ---- 7. 图标 ----
# 优先级: --icon PATH > --icon auto (favicon) > 首字母占位
ICON_SRC=""
if [[ -n "$ICON" && "$ICON" != "auto" ]]; then
    if [[ ! -f "$ICON" ]]; then
        echo "错误: 图标文件不存在: $ICON"
        exit 1
    fi
    ICON_SRC="$ICON"
elif [[ "$ICON" == "auto" ]]; then
    echo "==> 尝试从 ${DOMAIN} 抓取 favicon..."
    FAVICON="$(mktemp)"
    trap 'rm -f -- "$FAVICON"' EXIT
    # 带 UA 的通用抓取: 解析页面 <link rel=icon> → 回退标准路径 → Google 服务
    # 注意: python 退出码非 0 时 set -e 会终止脚本，必须用 if 包裹
    if python3 - "$URL" "$DOMAIN" "$FAVICON" << 'PYEOF'
import re, sys, urllib.request, os

url, domain, out = sys.argv[1], sys.argv[2], sys.argv[3]
UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/130.0.0.0 Safari/537.36"}

def fetch(u, binary=True):
    try:
        req = urllib.request.Request(u, headers=UA)
        with urllib.request.urlopen(req, timeout=10) as r:
            return r.read()
    except Exception:
        return None

def looks_image(data):
    if not data: return False
    return data[:8] == b"\x89PNG\r\n\x1a\n" or data[:4] in (b"\x00\x00\x01\x00", b"RIFF") or b"image" in data[:40]

candidates = []

# 1. 页面 HTML 里的 <link rel="icon"> / "apple-touch-icon">
html = fetch(url, binary=False)
if html:
    text = html.decode("utf-8", "ignore")
    for m in re.finditer(r'<link[^>]+(?:rel|href)="([^"]+)"[^>]*(?:rel|href)="([^"]+)"', text, re.I):
        href, rel = m.group(1), m.group(2)
        if "icon" in rel.lower() and href.lower().startswith(("http", "/")):
            candidates.append(href if href.startswith("http") else f"https://{domain}{href}")
    for m in re.finditer(r'<link[^>]+href="([^"]+)"[^>]*rel="([^"]*icon[^"]*)"', text, re.I):
        href = m.group(1)
        if href.lower().startswith(("http", "/")):
            candidates.append(href if href.startswith("http") else f"https://{domain}{href}")

# 2. 标准路径回退
candidates += [f"https://{domain}/favicon.ico", f"https://{domain}/favicon.png", f"https://{domain}/apple-touch-icon.png"]

# 3. Google favicon 服务（目标站被 CDN/Cloudflare 拦截时仍可用）
candidates += [f"https://www.google.com/s2/favicons?domain={domain}&sz=128"]

seen = set()
for cand in candidates:
    if cand in seen: continue
    seen.add(cand)
    data = fetch(cand)
    if looks_image(data):
        open(out, "wb").write(data)
        print(f"    favicon: {cand}")
        sys.exit(0)
sys.exit(1)
PYEOF
    then
        ICON_SRC="$FAVICON"
    else
        echo "警告: 未找到 favicon，使用占位图标"
    fi
fi

if [[ -n "$ICON_SRC" ]]; then
    python3 "$TEMPLATE_DIR/../icons.py" --icon "$ICON_SRC" --out "$OUT/src-tauri/icons"
else
    python3 "$TEMPLATE_DIR/../icons.py" --letter "$(python3 -c 'import sys; print(sys.argv[1][0])' "$NAME")" --out "$OUT/src-tauri/icons"
fi

# ---- 8. wrapper 脚本（Wayland 兼容 + 字体优化） ----
python3 - "$TEMPLATE_DIR/wrapper.sh" "$OUT/${BINNAME}.sh" "$BINNAME" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
src = src.replace("__BINNAME__", sys.argv[3])
open(sys.argv[2], "w").write(src)
PYEOF
chmod +x "$OUT/${BINNAME}.sh"

# ---- 9. .desktop ----
python3 - "$TEMPLATE_DIR/desktop.in" "$OUT/${PKGNAME}.desktop" \
    "$NAME" "$BINNAME" "$DOMAIN" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
name, binname, domain = sys.argv[3], sys.argv[4], sys.argv[5]
src = src.replace("__NAME__", name).replace("__BINNAME__", binname)
open(sys.argv[2], "w").write(src)
PYEOF

# ---- 10. PKGBUILD ----
python3 - "$TEMPLATE_DIR/PKGBUILD.in" "$OUT/PKGBUILD" \
    "$PKGNAME" "$VERSION" "$MAINTAINER" "$BINNAME" "$NAME" "$URL" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
pkgname, version, maintainer, binname, name, url = sys.argv[3:9]
src = (src.replace("__PKGNAME__", pkgname)
          .replace("__VERSION__", version)
          .replace("__MAINTAINER__", maintainer)
          .replace("__BINNAME__", binname)
          .replace("__NAME__", name)
          .replace("__URL__", url))
open(sys.argv[2], "w").write(src)
PYEOF

# ---- 11. .SRCINFO（占位 sha256，构建时更新） ----
cat > "$OUT/.SRCINFO" << EOF
pkgbase = ${PKGNAME}
	pkgdesc = Unofficial ${NAME} desktop wrapper for Linux, built with Tauri
	pkgver = ${VERSION}
	pkgrel = 1
	url = ${URL}
	arch = x86_64
	license = MIT
	depends = webkit2gtk-4.1
	depends = gtk3
	depends = libsoup3
	depends = glib2
	depends = libgl
	depends = hicolor-icon-theme
	source = ${PKGNAME}-${VERSION}-x86_64.tar.gz::https://github.com/USER/REPO/releases/download/v${VERSION}/${PKGNAME}-${VERSION}-x86_64.tar.gz
	source = ${PKGNAME}.desktop
	sha256sums = SKIP
	sha256sums = SKIP

pkgname = ${PKGNAME}
EOF

# ---- 12. release.sh（发布辅助） ----
python3 - "$TEMPLATE_DIR/release.sh.in" "$OUT/release.sh" \
    "$PKGNAME" "$BINNAME" "$VERSION" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
pkgname, binname, version = sys.argv[3], sys.argv[4], sys.argv[5]
src = (src.replace("__PKGNAME__", pkgname)
          .replace("__BINNAME__", binname)
          .replace("__VERSION__", version))
open(sys.argv[2], "w").write(src)
PYEOF
chmod +x "$OUT/release.sh"

# ---- 13. GitHub Actions（tag 推送 → 自动构建 + Release + AUR） ----
# GH_USER 用于 AUR job 的 fork 保护；缺省从 git remote 推断
GH_USER=""
if [[ -z "$GH_USER" ]]; then
    GH_USER="$(git config user.name 2>/dev/null || echo 'owner')"
fi
mkdir -p "$OUT/.github/workflows"
python3 - "$TEMPLATE_DIR/release.yml.in" "$OUT/.github/workflows/release.yml" \
    "$PKGNAME" "$BINNAME" "$GH_USER" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
pkgname, binname, gh_user = sys.argv[3], sys.argv[4], sys.argv[5]
src = (src.replace("__PKGNAME__", pkgname)
          .replace("__BINNAME__", binname)
          .replace("__GH_USER__", gh_user))
open(sys.argv[2], "w").write(src)
PYEOF

# 生成项目的 .gitignore
cat > "$OUT/.gitignore" << 'EOF'
/src-tauri/target/
/dist/
EOF

# ---- 14. README ----
python3 - "$TEMPLATE_DIR/README.md.in" "$OUT/README.md" \
    "$NAME" "$URL" "$PKGNAME" "$DOMAIN" << 'PYEOF'
import sys
src = open(sys.argv[1]).read()
name, url, pkgname, domain = sys.argv[3], sys.argv[4], sys.argv[5], sys.argv[6]
src = (src.replace("__NAME__", name)
          .replace("__URL__", url)
          .replace("__PKGNAME__", pkgname)
          .replace("__DOMAIN__", domain))
open(sys.argv[2], "w").write(src)
PYEOF

echo ""
echo "==> 完成！生成于 $OUT"
echo ""
echo "下一步:"
echo "  方式 A（推荐，全自动 CI）:"
echo "    1. cd $OUT && git init && git add -A && git commit -m init"
echo "    2. 创建 GitHub 仓库并推送（含 tag v${VERSION}）"
echo "    3. 在仓库 Settings → Secrets 配置 AUR_SSH_KEY（AUR SSH 私钥）"
echo "    4. git tag v${VERSION} && git push origin v${VERSION}  # 自动构建+发布+AUR"
echo ""
echo "  方式 B（手动）:"
echo "    1. cd $OUT && cargo tauri build --bundles deb   # 本地构建"
echo "    2. ./release.sh <github-user> <repo>            # 打包并发布 GitHub Release"
echo "    3. 推送 AUR（复制 PKGBUILD/.SRCINFO 到 AUR 仓库）"
