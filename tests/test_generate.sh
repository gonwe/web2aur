#!/usr/bin/env bash
# tauri-aur-scaffold 生成器集成测试
# 用法: ./tests/test_generate.sh   (需在项目根目录运行)

set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT

PASS=0
FAIL=0

ok()   { echo "  ✅ $1"; PASS=$((PASS+1)); }
bad()  { echo "  ❌ $1"; FAIL=$((FAIL+1)); }
check() { # check <描述> <条件>
    if eval "$2"; then ok "$1"; else bad "$1"; fi
}

echo "==> 测试: 基本生成（ASCII 名）"
"$ROOT/generate.sh" --name myapp --url https://example.com --out "$TEST_DIR" >/dev/null 2>&1
check "生成目录存在"            "[[ -d '$TEST_DIR/myapp' ]]"
check "Tauri 源码存在"          "[[ -f '$TEST_DIR/myapp/src-tauri/src/main.rs' ]]"
check "Cargo.toml 存在"         "[[ -f '$TEST_DIR/myapp/src-tauri/Cargo.toml' ]]"
check "tauri.conf.json 存在"    "[[ -f '$TEST_DIR/myapp/src-tauri/tauri.conf.json' ]]"
check "capability 存在"         "[[ -f '$TEST_DIR/myapp/src-tauri/capabilities/default.json' ]]"
check "PKGBUILD 存在"           "[[ -f '$TEST_DIR/myapp/PKGBUILD' ]]"
check ".SRCINFO 存在"           "[[ -f '$TEST_DIR/myapp/.SRCINFO' ]]"
check ".desktop 存在"           "[[ -f '$TEST_DIR/myapp/myapp-desktop-bin.desktop' ]]"
check "wrapper 脚本存在"        "[[ -x '$TEST_DIR/myapp/myapp-desktop.sh' ]]"
check "release.sh 存在"         "[[ -x '$TEST_DIR/myapp/release.sh' ]]"
check "GitHub Actions 存在"     "[[ -f '$TEST_DIR/myapp/.github/workflows/release.yml' ]]"
check "图标生成 (32x32)"        "[[ -f '$TEST_DIR/myapp/src-tauri/icons/32x32.png' ]]"
check "图标生成 (icon.png)"     "[[ -f '$TEST_DIR/myapp/src-tauri/icons/icon.png' ]]"
check "dist/ 存在"              "[[ -f '$TEST_DIR/myapp/dist/index.html' ]]"
check "无 paste 代码"           "! grep -q get_clipboard_image '$TEST_DIR/myapp/src-tauri/src/main.rs'"
check "无 paste 依赖"           "! grep -q arboard '$TEST_DIR/myapp/src-tauri/Cargo.toml'"
check "无 paste 权限"           "! grep -q allow-get-clipboard-image '$TEST_DIR/myapp/src-tauri/capabilities/default.json'"
check "无 paste 命令注册"       "! grep -q 'allow-get-clipboard-image\|get_clipboard_image' '$TEST_DIR/myapp/src-tauri/build.rs'"

echo "==> 测试: 中文名需要 --slug"
"$ROOT/generate.sh" --name 中文 --url https://example.com --out "$TEST_DIR" >/dev/null 2>&1
check "中文名无 slug 应失败" "[[ \$? -ne 0 ]]"

echo "==> 测试: 中文名 + --slug"
"$ROOT/generate.sh" --name 豆包 --slug doubao --url https://www.doubao.com/chat/ \
    --paste --hide-text "下载豆包电脑版" --out "$TEST_DIR" >/dev/null 2>&1
check "slug 生效 (目录 doubao)"       "[[ -d '$TEST_DIR/doubao' ]]"
check "slug 干净 (无尾中划线)"        "[[ ! -d '$TEST_DIR/doubao-' ]]"
check "pkgname 正确"                  "grep -q 'pkgname=doubao-desktop-bin' '$TEST_DIR/doubao/PKGBUILD'"
check "paste 代码注入"                "grep -q get_clipboard_image '$TEST_DIR/doubao/src-tauri/src/main.rs'"
check "paste 依赖注入"                "grep -q arboard '$TEST_DIR/doubao/src-tauri/Cargo.toml'"
check "paste ACL 权限"                "grep -q allow-get-clipboard-image '$TEST_DIR/doubao/src-tauri/capabilities/default.json'"
check "build.rs AppManifest"          "grep -q AppManifest '$TEST_DIR/doubao/src-tauri/build.rs'"
check "hide-text 注入"                "grep -q '下载豆包电脑版' '$TEST_DIR/doubao/src-tauri/src/main.rs'"
check "INIT_SCRIPT head 保护"         "grep -q 'document.head || document.documentElement' '$TEST_DIR/doubao/src-tauri/src/main.rs'"
check "wrapper Wayland 兼容"          "grep -q WEBKIT_DISABLE_COMPOSITING_MODE '$TEST_DIR/doubao/doubao-desktop.sh'"
check "desktop WMClass 匹配"          "grep -q 'StartupWMClass=doubao-desktop.bin' '$TEST_DIR/doubao/doubao-desktop-bin.desktop'"
check "PKGBUILD 多尺寸图标"           "grep -q 'for size in 48 64 128 256' '$TEST_DIR/doubao/PKGBUILD'"
check "CI workflow 存在"              "[[ -f '$TEST_DIR/doubao/.github/workflows/release.yml' ]]"
check "CI workflow 含 AUR 推送"       "grep -q 'aur.archlinux.org' '$TEST_DIR/doubao/.github/workflows/release.yml'"

echo "==> 测试: URL 校验"
"$ROOT/generate.sh" --name x --url "not-a-url" --out "$TEST_DIR" >/dev/null 2>&1
check "非法 URL 应失败" "[[ \$? -ne 0 ]]"

echo "==> 测试: 版本校验"
"$ROOT/generate.sh" --name x --url https://example.com --version abc --out "$TEST_DIR" >/dev/null 2>&1
check "非法版本应失败" "[[ \$? -ne 0 ]]"
"$ROOT/generate.sh" --name myapp2 --url https://example.com --version 1.2.3 --out "$TEST_DIR" >/dev/null 2>&1
check "合法版本 1.2.3 生效" "grep -q '1.2.3' '$TEST_DIR/myapp2/src-tauri/Cargo.toml'"

echo "==> 测试: 幂等重建"
"$ROOT/generate.sh" --name myapp --url https://example.com --out "$TEST_DIR" >/dev/null 2>&1
check "重复生成不报错" "[[ \$? -eq 0 ]]"

echo "==> 测试: favicon 抓取 (--icon auto)"
"$ROOT/generate.sh" --name favapp --url https://example.com --icon auto --out "$TEST_DIR" >/dev/null 2>&1
check "auto 模式成功或优雅降级" "[[ \$? -eq 0 ]]"

echo ""
echo "===== 结果: $PASS 通过, $FAIL 失败 ====="
[[ $FAIL -eq 0 ]] || exit 1
