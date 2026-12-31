<div align="center">

# Tauri AUR Scaffold

**给定任意网站 URL，一键生成 Tauri v2 Linux 桌面封装、多尺寸图标、Arch Linux AUR 包与 GitHub Actions 发布流水线**

[![CI](https://github.com/gonwe/tauri-aur-scaffold/actions/workflows/ci.yml/badge.svg)](https://github.com/gonwe/tauri-aur-scaffold/actions)
[![Tauri v2](https://img.shields.io/badge/Tauri-v2-FFC131?logo=tauri&logoColor=black)](https://tauri.app/)
[![Arch Linux AUR](https://img.shields.io/badge/Arch%20Linux-AUR-1793D1?logo=archlinux&logoColor=white)](#发布流程)
[![Tests](https://img.shields.io/badge/Tests-38%20Checks-00B578)](#测试)
[![License: MIT](https://img.shields.io/badge/License-MIT-00B578.svg)](#许可证与安全说明)

简体中文 | [English](README.en.md)

</div>

---

## 为什么做 Tauri AUR Scaffold？

在维护 [doubao-desktop](https://github.com/gonwe/doubao-desktop) 与 [chatgpt-webapp](https://github.com/gonwe/chatgpt-webapp) 过程中，Linux WebKitGTK + Wayland + Tauri v2 + AUR 打包存在大量重复坑点。  
**Tauri AUR Scaffold** 将所有实测通过的工程修复固化为一套可复用脚手架，一行命令即可生成完整项目：

| 常见坑点 | 内置修复方案 |
| :--- | :--- |
| Tauri v2 远程页面调用自定义命令被 ACL 拦截 | `build.rs` 通过 `AppManifest::commands()` 生成权限 + capability 显式放行目标源 |
| `initialization_script` 在 document-start 时 `document.head` 为 `null` | CSS 注入回退 `(document.head \|\| document.documentElement)`，DOM 操作延迟至 `DOMContentLoaded` |
| WebKitGTK 粘贴事件丢失剪贴板图片 | 可选 `--paste`：Rust 读取原生剪贴板 → Canvas 转 PNG → 仅限受信任 HTTPS 源重派发 |
| Wayland 下 GBM buffer 创建失败闪退 | 启动包装脚本自动配置 `WEBKIT_DISABLE_COMPOSITING_MODE=1` |
| WebKitGTK 中文字体渲染割裂 | 内置 CJK 字体栈 CSS 注入与 FreeType 渲染调优 |
| 任务栏 / 应用菜单图标缺失 | 自动生成 48/64/128/256 多尺寸图标与匹配的 `StartupWMClass` |

---

## 快速开始

### 环境要求

- **生成器运行依赖**：`bash`、`git`、`python3` 与 `Pillow`（Arch：`sudo pacman -S python-pillow`；其他系统可在 venv 中 `pip install Pillow`）
- **编译生成的 Tauri 应用时**：Rust / `cargo-tauri` 以及 WebKitGTK 4.1 / GTK 3 开发库（见 [Tauri Prerequisites](https://v2.tauri.app/start/prerequisites/)）

### 生成示例

```bash
git clone https://github.com/gonwe/tauri-aur-scaffold.git
cd tauri-aur-scaffold

# 简单封装任意网站
bash generate.sh --name MyTool --url https://example.com --out ./dist

# 启用图片粘贴修复 + 隐藏网页下载按钮 + 自动抓取网站图标
bash generate.sh --name MyChat --slug mychat --url https://example.com/chat \
  --paste --hide-text "下载桌面端" --icon auto --out ./dist
```

> 安全默认行为：输出目录已存在时默认拒绝覆盖，仅在明确传入 `--force` 时才清理并重新生成。

---

## CLI 参数说明

| 参数 | 必需 | 说明 |
| :--- | :---: | :--- |
| `--name NAME` | ✅ | 应用显示名称 |
| `--url URL` | ✅ | 目标网站 URL |
| `--slug STR` | 可选 | 包名与目录名（默认由 `--name` 转换；中文名需手动指定） |
| `--icon PATH\|auto` | 可选 | 自定义 PNG 图标路径；`auto` 自动抓取网站 favicon，缺省生成首字母占位图标 |
| `--paste` | 可选 | 启用 WebKitGTK 剪贴板图片粘贴 IPC 桥接（**仅建议对可信 HTTPS 站点开启**） |
| `--hide-text TEXT` | 可选 | 隐藏页面上文本完全匹配的指定按钮 |
| `--maintainer STR` | 可选 | AUR 维护者信息（默认从本地 `git config` 读取） |
| `--version VER` | 可选 | 初始语义化版本号（默认 `0.1.0`） |
| `--out DIR` | 可选 | 输出根目录（默认 `./dist`） |
| `--force` | 可选 | 允许删除并重建已存在的输出目录 |

---

## 生成目录结构

```text
dist/<slug>/
├── src-tauri/                      # Tauri v2 Rust 工程
│   ├── Cargo.toml / build.rs / tauri.conf.json
│   ├── capabilities/default.json
│   ├── icons/                      # 32 / 128 / 128@2x / .ico / .icns
│   └── src/main.rs                 # 窗口初始化与注入脚本
├── dist/index.html                 # Tauri 构建占位前端
├── .github/workflows/release.yml   # Tag 触发自动构建 → GitHub Release → 同步 AUR
├── <bin>.sh                        # Wayland & CJK 字体兼容启动脚本
├── <pkg>.desktop                   # Linux 桌面入口文件
├── PKGBUILD / .SRCINFO             # Arch Linux AUR 包定义
├── release.sh                      # 手动打包与校验和更新脚本
└── README.md                       # 内置非官方免责声明模板
```

---

## 发布流程

### 方式 A：GitHub Actions 全自动发布（推荐）

```bash
cd dist/<slug>
git init && git add -A && git commit -m "chore: initial scaffold"
git remote add origin git@github.com:<user>/<repo>.git
git push -u origin main

# 在仓库 Settings → Secrets 中配置 AUR_SSH_KEY（AUR 账号 SSH 私钥）
git tag v0.1.0 && git push origin v0.1.0
```

> AUR 推送任务仅在 `github.repository_owner` 匹配维护者时触发，Fork 仓库不会误推送。

### 方式 B：本地手动构建与发布

```bash
cd dist/<slug>
cargo tauri build --bundles deb
./release.sh <github-user> <github-repo>
```

---

## 下游维护项目与测试

本脚手架作为以下公开桌面封装的共用工程母版（共性修复优先沉淀在模板中，再审查移植至下游）：

| 下游项目 | AUR 包名 | 仓库地址 |
| :--- | :--- | :--- |
| **Doubao Desktop** | `doubao-desktop-bin` | [gonwe/doubao-desktop](https://github.com/gonwe/doubao-desktop) |
| **ChatGPT Webapp** | `chatgpt-webapp-desktop-bin` | [gonwe/chatgpt-webapp](https://github.com/gonwe/chatgpt-webapp) |

运行内置 38 项集成测试（参数校验、生成结构、`--paste` 注入与 CI 模板检查）：

```bash
./tests/test_generate.sh
```

---

## 许可证与安全说明

- **安全边界**：`--paste` 会向目标 HTTPS 源开放原生剪贴板图片读取命令（已过滤合成事件并限制尺寸），**请仅对完全信任的站点启用**；生成出的 `PKGBUILD`、工作流和免责声明在公开发布前请逐项人工审阅。
- **许可证**：MIT（生成的封装项目请自行确认对应服务条款与第三方品牌免责声明）。
- **维护者**：[gonwe](https://github.com/gonwe) · [项目规范](https://github.com/gonwe/gonwe/blob/main/PROJECT_STANDARDS.md)
