## ChatFloat V1.2.1 · 修复全屏时窗口消失

- 修复点击蓝色悬浮球后，聊天窗口有时停留在其他桌面的问题。切到其他应用的全屏空间后，点击蓝球即可在当前屏幕找回聊天窗口。
- 修复右键点击悬浮球后设置窗口有时无法显示的问题。
- 保留原有快捷键、窗口设置和中文输入焦点。若希望聊天窗口一直显示，请在设置中将「切换到其他应用后」设为「不自动隐藏」。

## 安装和验证

下载 `ChatFloat-1.2.1-macOS-universal.zip`。保存草稿，退出旧版，解压后将 ChatFloat.app 拖入「应用程序」。适用于 macOS 13 及以上。应用采用临时签名，未经 Apple 公证。

在 Apple 芯片 Mac 上，调试版和发布版各通过 20 项测试。新增检查会核对 macOS 当前屏幕上的窗口列表，验证聊天和设置窗口确实可见。通用安装包包含 Intel 架构，未在 Intel 实机上运行。

SHA-256 为 `a0f1b1c9f32e827f227c19c39a6d689d32e0a0fb4b36cd7e86db2e534e1f8c85`。

[更新日志](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/blob/8567e7c735bda1cdf14637096fe75ce2b845f012/CHANGELOG.md) · [完整改动](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/compare/V1.2.0...V1.2.1)
