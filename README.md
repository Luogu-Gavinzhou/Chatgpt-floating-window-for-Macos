# 重要提醒 Warning

本项目由 AI 辅助生成，旨在帮助学习。不保证不存在漏洞，未经安全评估请勿用于生产。使用风险由使用者自行承担。项目采用 [MIT 许可证](LICENSE)。

This project was developed with AI assistance for educational purposes. No guarantee is made that it is free of vulnerabilities or bugs. Do not use it in production without proper security review. All risks arising from use are borne by the user. Licensed under the [MIT License](LICENSE).

# ChatFloat for macOS

[下载最新版本](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/releases/latest) · [更新日志](CHANGELOG.md)

一个轻量、简洁的 macOS ChatGPT 悬浮窗工具。

**不需要单独配置 API Key，使用你自己的 ChatGPT 网页账号即可。**

ChatFloat 使用原生 macOS 窗口承载官方 ChatGPT 网站，让你在处理文档、浏览网页或编写代码时，不必频繁切换应用。

## 功能特性

- **悬浮球交互**：蓝色悬浮球始终可见，可独立拖动。点击打开 ChatGPT，再次点击将聊天窗口移回屏幕内。
- **窗口始终置顶**：使用 AppKit 浮动窗口层级。
- **跨 Spaces 显示**：支持加入多个桌面空间及全屏辅助窗口行为。
- **展开窗口拖动和缩放**：拖动标题区域可将窗口移出屏幕底部，松手后保持位置。调整大小后自动记忆。
- **位置和尺寸记忆**：通过 UserDefaults 保存悬浮球坐标和展开窗口尺寸。
- **登录状态持久化**：使用 `WKWebsiteDataStore.default()`，网站 Cookie 和会话由 WebKit 管理。
- **加载失败重试**：显示加载错误，并提供重新加载操作。
- **站内导航和外部链接处理**：ChatGPT / OpenAI 与常见身份认证页面在应用内打开；其他主框架网页链接交给系统默认浏览器。
- **原生技术栈**：Swift、SwiftUI、AppKit 和 WebKit。

## 运行环境

- macOS 13 或更高版本（部署目标），系统自带 WebKit。
- 构建需要 Xcode 15 或更高版本和 Swift 5.9 或更高版本。
- 项目使用 Swift Package Manager，无第三方依赖。

## 安装与运行

在 [Releases](https://github.com/Luogu-Gavinzhou/Chatgpt-floating-window-for-Macos/releases) 下载应用压缩包，解压后将 `ChatFloat.app` 拖入「应用程序」。升级前请先保存草稿并退出旧版。发布包使用临时签名，未经 Apple 公证。

自行构建时，克隆或下载项目，在项目根目录执行以下命令。

```sh
./build-app.sh
open .build/ChatFloat.app
```

脚本默认生成适用于本机架构的应用。使用 `./build-app.sh --universal` 可同时构建 Apple 芯片和 Intel 两种架构。首次展开时在 ChatGPT 网页内登录。

日常使用建议始终运行同一份应用。打包脚本使用固定的 Bundle Identifier `io.github.luogu-gavinzhou.ChatFloat`。之前自行创建的 Xcode 工程若使用了不同的标识，可能需要重新登录并设置位置。

开发时可以用 Xcode 打开 `Package.swift`，选择 `ChatFloat` 和 My Mac 运行，也可以执行 `swift run ChatFloat`。在有图形桌面的 Mac 上执行 `swift test` 可运行离线测试，无需登录账号。

## 使用方法

1. 启动应用后，屏幕上会出现蓝色悬浮球。
2. 点击悬浮球打开 ChatGPT。悬浮球仍会显示，可以单独拖动。
3. 拖动顶部 ChatFloat 标题区域移动聊天窗口。可以将窗口拖到屏幕下方，点击悬浮球即可将它移回球所在的屏幕，保留窗口尺寸和当前网页。
4. 拖动展开窗口的边缘或角落调整大小。
5. 点击右上角的减号按钮收起窗口。
6. 应用独立保存悬浮球位置和展开窗口尺寸。移动展开窗口不会改变悬浮球位置。
7. 网页加载失败时点击「重新加载」重新打开 ChatGPT 首页。

## 技术结构

| 组件 | 职责 |
| --- | --- |
| `ChatFloatApp` | SwiftUI 应用入口 |
| `ChatFloatAppDelegate` | 应用生命周期和控制器创建 |
| `FloatingState` | 展开状态、位置和尺寸持久化 |
| `WebViewStore` | 单例 WKWebView、导航状态、错误恢复和导航策略 |
| `WebContentView` | 网页加载状态和错误提示 |
| `ChatFloatPanel` | 可成为 Key Window 的无标题栏浮动面板 |
| `ChatFloatWindowController` | 窗口展开、收起、拖动、屏幕边界和尺寸约束 |
| `FloatingBallView`、`ChatPanelView` | 分别显示悬浮球和聊天窗口 |
| `DragSurfaceView` | 悬浮球点击、屏幕坐标拖动和标题栏收起按钮 |

## 隐私与安全

- 应用加载官方 ChatGPT 网站：<https://chatgpt.com/>
- 使用 WebKit 默认网站数据存储；登录 Cookie 和网页数据由 WebKit 管理。
- 当前源码没有自行实现 ChatGPT API 调用，也没有发现主动上传用户对话或遥测数据的代码路径。
- ChatGPT 登录状态受网站认证策略影响，不能保证永久有效。
- 应用内允许通过 HTTPS 默认端口访问 `chatgpt.com`、`openai.com` 及其子域，以及 `accounts.google.com`、`appleid.apple.com`、`login.microsoftonline.com` 和 `login.live.com`。其他普通主框架网页链接交给系统浏览器打开。跨域子框架由 WebKit 处理。
- 不要在不可信设备上登录个人账号。

> 域名白名单可能需要随着官方登录流程变化而维护。不要将不受信任的网页加入应用内白名单。

## 当前限制与后续工作

- 在 Apple Silicon、macOS 14.4.1、Xcode 15.3 上进行了本地验证。不同系统版本、多显示器和全屏应用的实际显示行为仍需分别验证。
- 窗口使用 AppKit 的浮动层级。系统级界面和部分独占全屏应用可能覆盖它。
- 登录弹窗复用当前网页视图。第三方身份提供商可能限制内嵌浏览器或要求独立弹窗。

## 参与贡献

欢迎提交 Issue 和 Pull Request。提交问题时建议附上 macOS 版本、Mac 芯片型号、复现步骤、预期与实际行为，以及不包含账号凭据的相关日志或截图。



