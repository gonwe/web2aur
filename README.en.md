<div align="center">

# Tauri AUR Scaffold

**Generate a Tauri v2 Linux desktop wrapper, multi-size icons, Arch Linux AUR packaging, and a GitHub Actions release pipeline from any website URL.**

[![CI](https://github.com/gonwe/tauri-aur-scaffold/actions/workflows/ci.yml/badge.svg)](https://github.com/gonwe/tauri-aur-scaffold/actions)
[![Tauri v2](https://img.shields.io/badge/Tauri-v2-FFC131?logo=tauri&logoColor=black)](https://tauri.app/)
[![Arch Linux AUR](https://img.shields.io/badge/Arch%20Linux-AUR-1793D1?logo=archlinux&logoColor=white)](#release-workflow)
[![Tests](https://img.shields.io/badge/Tests-38%20Checks-00B578)](#testing)
[![License: MIT](https://img.shields.io/badge/License-MIT-00B578.svg)](#license--security)

[简体中文](README.md) | English

</div>

---

## Overview

**Tauri AUR Scaffold** codifies hard-won Linux WebKitGTK, Wayland, Tauri v2, and AUR packaging fixes discovered while maintaining [doubao-desktop](https://github.com/gonwe/doubao-desktop) and [chatgpt-webapp](https://github.com/gonwe/chatgpt-webapp):

- **Tauri v2 remote-origin ACL permissions** generated cleanly via `AppManifest::commands()` + scoped capabilities.
- **Safe `initialization_script` injection** handling null `document.head` at document-start.
- **Optional WebKitGTK clipboard image paste bridge** (`--paste`) scoped to trusted HTTPS origins.
- **Wayland compatibility** (`WEBKIT_DISABLE_COMPOSITING_MODE=1`) and CJK font stack tuning.
- **Multi-size desktop icons** (48/64/128/256) with matching `StartupWMClass`, `PKGBUILD`, `.SRCINFO`, and GitHub Actions release automation.

---

## Quick Start

Requirements: `bash`, `git`, `python3`, and `Pillow` (`python-pillow` on Arch Linux). Building the generated app requires Rust, `cargo-tauri`, and WebKitGTK 4.1 development libraries.

```bash
git clone https://github.com/gonwe/tauri-aur-scaffold.git
cd tauri-aur-scaffold

bash generate.sh --name MyTool --url https://example.com --out ./dist

# With clipboard image paste, hidden button text, and automatic favicon fetch:
bash generate.sh --name MyChat --slug mychat --url https://example.com/chat \
  --paste --hide-text "Download Desktop App" --icon auto --out ./dist
```

Existing output directories are preserved by default; pass `--force` explicitly to overwrite.

---

## Maintained Downstream Wrappers

| Project | AUR Package | Repository |
| :--- | :--- | :--- |
| **Doubao Desktop** | `doubao-desktop-bin` | [gonwe/doubao-desktop](https://github.com/gonwe/doubao-desktop) |
| **ChatGPT Webapp** | `chatgpt-webapp-desktop-bin` | [gonwe/chatgpt-webapp](https://github.com/gonwe/chatgpt-webapp) |

Disposable example scripts are included under `examples/generate-wrapper.sh`.

---

## Release Workflow

Push a generated project to GitHub, add `AUR_SSH_KEY` to repository Secrets, and push a version tag (`v0.1.0`) to trigger automated Linux build, GitHub Release creation, and AUR push. Or build locally with `cargo tauri build --bundles deb` and `./release.sh <user> <repo>`.

---

## Testing

```bash
./tests/test_generate.sh   # 38 integration tests covering CLI validation, layout, --paste & CI templates
```

---

## License & Security

- Only enable `--paste` for trusted HTTPS origins; review all generated packaging, workflows, and third-party disclaimers before publishing.
- **License**: MIT · Maintainer: [gonwe](https://github.com/gonwe) · [Project standards](https://github.com/gonwe/gonwe/blob/main/PROJECT_STANDARDS.md)
