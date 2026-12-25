## ChatFloat V1.1.0

聊天窗口打开后，悬浮球会留在屏幕上。窗口拖出屏幕底部时，点击悬浮球就能找回正在使用的页面。

### 本次更新

- 修复中文输入法焦点、悬浮球拖动抖动和窗口缩放限制问题。
- 预先初始化 WebKit，点击展开后才访问 ChatGPT。缩放结束时一次保存最终尺寸。
- 网页加载失败时可重试。常见登录页面保留在应用内，其他外链在默认浏览器打开。
- 新增通用构建和 MIT 许可证。

### 下载与升级

下载 **ChatFloat-1.1.0-macOS-universal.zip**，解压后将 ChatFloat.app 拖入「应用程序」。请先保存草稿并退出旧版。旧版应用标识不同时，可能需要重新登录并设置悬浮球位置。

- macOS 13 及以上，支持 Apple 芯片和 Intel。已在 Apple 芯片、macOS 14.4.1 上运行验证。Intel 版本已完成构建和签名校验，未在 Intel 真机测试。
- 应用使用临时签名，未经 Apple 公证。也可按 [README](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/blob/93b730482e1ec4b385596922de03a5e41b20f9f9/README.md) 从源代码构建。
- SHA-256 `f208f3ad907b4ebaad325834bb9cf30bf56a446bffb60df104fae5383aafc83e`

[完整更新日志](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/blob/93b730482e1ec4b385596922de03a5e41b20f9f9/CHANGELOG.md) · [与 V1.0.0 对比](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/compare/V1.0.0...V1.1.0)
