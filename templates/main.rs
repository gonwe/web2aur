// Tauri 桌面封装 — 由 tauri-aur-scaffold 生成
// 注意: 此文件为模板生成，修改后建议同步更新生成器模板 templates/main.rs

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use tauri::{WebviewUrl, WebviewWindowBuilder};

__PASTE_IMPORTS__

__PASTE_COMMAND__

const INIT_SCRIPT: &str = r#"
(function() {
    // CJK font rendering tweaks for WebKitGTK.
    // NOTE: this script runs at document start (UserScriptInjectionTime::Start),
    // so document.head may not exist yet — guard against it.
    var s = document.createElement('style');
    s.textContent = '*{font-family:"PingFang SC","Noto Sans CJK SC",'
        +'"Source Han Sans CN","Microsoft YaHei","WenQuanYi Micro Hei",'
        +'sans-serif!important;-webkit-font-smoothing:antialiased!important}';
    (document.head || document.documentElement).appendChild(s);

    function setup() {
        // 隐藏网页上文本完全匹配的按钮（可选）
        var HIDE_TEXT = '__HIDE_TEXT__';
        var tid = null;
        function hideBtn() {
            if (!HIDE_TEXT) return;
            var btns = document.querySelectorAll('button');
            for (var i = 0; i < btns.length; i++) {
                if (btns[i].textContent.trim() === HIDE_TEXT) {
                    btns[i].style.display = 'none';
                    clearInterval(tid);
                    return;
                }
            }
        }
        hideBtn();
        tid = setInterval(hideBtn, 1000);

        __PASTE_LISTENER__
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', setup);
    } else {
        setup();
    }
})();
"#;

fn main() {
    let builder = tauri::Builder::default()
        __PASTE_HANDLER__
        .setup(|app| {
            let _window = WebviewWindowBuilder::new(
                app,
                "main",
                WebviewUrl::External("__APP_URL__".parse().unwrap()),
            )
            .title("__APP_NAME__")
            .inner_size(1200.0, 800.0)
            .min_inner_size(600.0, 400.0)
            .initialization_script(INIT_SCRIPT)
            .build()?;

            Ok(())
        });

    builder
        .run(tauri::generate_context!())
        .expect("error while running app");
}
