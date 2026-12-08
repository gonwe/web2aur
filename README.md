# Tauri AUR Scaffold

[English](#tauri-aur-scaffold) | [简体中文](#简体中文)

Maintainer: [gonwe](https://github.com/gonwe) · [Project standards](https://github.com/gonwe/gonwe/blob/main/PROJECT_STANDARDS.md)

Generate a Linux desktop wrapper from a website URL, with Tauri configuration, icons, AUR packaging metadata and a GitHub Actions release template.

## Quick start

Requirements: Bash, Git, Python 3 and Pillow (`python3 -m pip install Pillow` in a virtual environment, or `python-pillow` on Arch Linux). Rust, Tauri CLI and WebKitGTK development libraries are needed to compile the generated application.

```bash
bash generate.sh --name MyTool --url https://example.com --out ./dist
```

An existing output directory is preserved by default; `--force` explicitly deletes and regenerates it. Inspect all generated packaging and workflow files before running them. `--paste` grants the selected HTTPS site a native clipboard-image IPC command; only enable it for sites you trust. A generated project is not automatically a verified or published AUR package.

## Maintained desktop wrappers

The generator is the shared starting point for the maintainer's Linux desktop wrappers. Fix reusable WebKitGTK, clipboard, icon, packaging and release behavior in this repository first; review and port applicable changes to each downstream project without changing its established package name, signing identity or release URLs.

| Project | Existing package | Source and releases |
| --- | --- | --- |
| ChatGPT Webapp | `chatgpt-webapp-desktop-bin` | [gonwe/chatgpt-webapp](https://github.com/gonwe/chatgpt-webapp) |
| Doubao Desktop | `doubao-desktop-bin` | [gonwe/doubao-desktop](https://github.com/gonwe/doubao-desktop) |

Generate a disposable example locally (review generated files before building or publishing):

```bash
bash generate.sh --name ChatGPT --slug chatgpt-webapp --url https://chatgpt.com/ --paste --out ./dist
bash generate.sh --name Doubao --slug doubao --url https://www.doubao.com/chat/ --paste --out ./dist
```

These are generator examples, not in-place replacements for the existing release repositories. Do not regenerate over a checked-out application, replace its icons or publish its AUR package automatically. The `--paste` option grants the configured HTTPS origin access to the clipboard-image IPC bridge; enable it only for trusted sites.

## 简体中文

给定一个网站 URL，一键生成 **Tauri 桌面封装 + AUR 包配置** 的完整项目。

## 背景

这是 [doubao-desktop](https://github.com/gonwe/doubao-desktop)（豆包 Linux 桌面封装）开发过程中踩坑经验的固化。把「给定一个网页，封装成 Tauri 桌面应用并发布到 AUR」这件事自动化。

内置了以下经过实测的坑位修复：

| 坑 | 修复 |
|----|------|
| Tauri v2 远程页面调用自定义命令被 ACL 拦截 | `build.rs` 用 `AppManifest::commands()` 生成权限 + capability 显式授权 |
| `initialization_script` 在 document start 时 `document.head` 为 null 崩溃 | CSS 注入用 `(document.head \|\| document.documentElement)`，逻辑延迟到 DOMContentLoaded |
| WebKitGTK paste 事件不携带图片数据 | 可选 `--paste`：Rust 命令读原生剪贴板 → canvas 转 PNG → 合成 paste 事件重派发 |
| Wayland 下 GBM buffer 创建失败闪退 | 启动 wrapper 脚本设置 `WEBKIT_DISABLE_COMPOSITING_MODE=1` |
| WebKitGTK 中文字体渲染不一致 | CSS 注入字体栈 + FreeType 渲染参数 |
| 任务栏图标不显示 | 安装 48/64/128/256 多尺寸图标 + `StartupWMClass` 匹配二进制名 |

## 用法

```bash
./generate.sh --name <应用名> --url <网站URL> [选项]
```

### 必选

| 参数 | 说明 |
|------|------|
| `--name NAME` | 应用名（如 豆包） |
| `--url URL` | 要封装的网站 URL |

### 可选

| 参数 | 说明 |
|------|------|
| `--icon PATH` | 应用图标 PNG；`--icon auto` 自动从网站抓 favicon（缺省生成首字母占位图标） |
| `--paste` | 启用剪贴板图片粘贴支持（WebKitGTK 修复） |
| `--hide-text TEXT` | 隐藏网页上文本完全等于该值的按钮（如 `"下载豆包电脑版"`） |
| `--maintainer STR` | AUR 维护者（默认从 git config 读取） |
| `--slug STR` | pkgname/目录名 slug（默认由 `--name` 转换；中文名需手动指定） |
| `--version VER` | 初始版本号，semver 格式（默认 `0.1.0`） |
| `--out DIR` | 输出目录（默认 `./dist`） |

### 示例

```bash
# 豆包（带图片粘贴 + 隐藏下载按钮 + 自动抓 favicon）
./generate.sh --name 豆包 --slug doubao --url https://www.doubao.com/chat/ \
    --paste --hide-text "下载豆包电脑版" --icon auto

# 简单封装任意网站
./generate.sh --name MyTool --url https://example.com
```

## 生成物

```
dist/<slug>/
├── src-tauri/              # Tauri 项目
│   ├── Cargo.toml
│   ├── build.rs
│   ├── tauri.conf.json
│   ├── capabilities/default.json
│   ├── icons/              # 32/128/128@2x/ico/icns
│   └── src/main.rs         # 窗口 + INIT_SCRIPT（字体/隐藏/粘贴）
├── dist/index.html         # Tauri build 所需的空前端
├── .github/workflows/release.yml  # CI：tag 触发自动构建+Release+AUR
├── <bin>.sh                # 启动脚本（Wayland 兼容 + 字体优化）
├── <pkg>.desktop           # 桌面入口
├── PKGBUILD                # AUR 包配置
├── .SRCINFO                # AUR 元数据
├── release.sh              # 手动打包发布辅助脚本
└── README.md               # 非官方 Disclaimer 版说明
```

## 发布流程

### 方式 A：全自动 CI（推荐）

生成的项目内置 GitHub Actions。推送 tag 后自动完成：构建 Linux 二进制 → 打包 → 创建 GitHub Release → 推送 AUR。

```bash
cd dist/<slug>
git init && git add -A && git commit -m init
# 创建 GitHub 仓库并推送
git remote add origin git@github.com:<user>/<repo>.git
git push -u origin main

# 配置 Secret：仓库 Settings → Secrets → AUR_SSH_KEY
# （AUR 账号的 SSH 私钥，公钥添加到 https://aur.archlinux.org 账户）

# 发布
git tag v0.1.0 && git push origin v0.1.0
```

> 注意：AUR job 只在 `github.repository_owner` 匹配维护者时运行，fork 不会误推 AUR。

### 方式 B：手动

```bash
# 1. 本地构建
cd dist/<slug>
cargo tauri build --bundles deb

# 2. 打包 + 发布到 GitHub Releases
./release.sh <github-user> <github-repo>

# 3. 更新 PKGBUILD 的 sha256（release.sh 已自动处理）

# 4. 推送 AUR（在 AUR 仓库目录）
cd <aur-repo>
cp ../dist/<slug>/PKGBUILD .
cp ../dist/<slug>/.SRCINFO .
makepkg --printsrcinfo > .SRCINFO
git add -A && git commit -m "v0.1.0" && git push
```

## 测试

```bash
./tests/test_generate.sh   # 38 项集成测试：参数校验、生成结构、paste 注入、CI 产物等
```

## 依赖

生成器运行时：
- bash、python3 + Pillow

生成的 Tauri 项目构建时需要：
- Rust / cargo、cargo-tauri (tauri-cli)
- webkit2gtk-4.1、gtk3、libsoup3 等（见 [Tauri 文档](https://v2.tauri.app/start/prerequisites/)）

## License

MIT。生成的封装项目请自行配置 License 与 Disclaimer（模板已内置非官方声明）。

### 安全与维护

输出目录已存在时默认拒绝覆盖；仅在明确确认后使用 `--force`。`--paste` 仅允许 HTTPS 页面，忽略合成粘贴事件，但受信任站点仍可调用原生剪贴板 IPC。生成的包、工作流及许可证声明需要在发布前逐项审核。

### 下游桌面应用维护

生成器作为共用工程模板维护；豆包与 ChatGPT 保留原公开仓库、AUR 包名和发布地址。共性问题先在模板中修复，再审查并移植至下游，避免重复开发。示例生成命令不等于现有软件的完整构建验收，禁止直接覆盖现有项目或自动发布。
