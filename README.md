# ChatFloat for macOS

一个轻量、简洁的 macOS ChatGPT 悬浮窗工具。

**不需要单独配置 API Key，使用你自己的 ChatGPT 网页账号即可。**

ChatFloat 使用原生 macOS 窗口承载官方 ChatGPT 网站，让你在处理文档、浏览网页或编写代码时，不必频繁切换应用。

## 功能特性

- **悬浮球交互**：蓝色圆形悬浮球，点击展开 ChatGPT，拖动即可调整位置。
- **窗口始终置顶**：使用 AppKit 浮动窗口层级。
- **跨 Spaces 显示**：支持加入多个桌面空间及全屏辅助窗口行为。
- **展开窗口拖动和缩放**：拖动标题区域移动窗口，调整大小后自动记忆。
- **位置和尺寸记忆**：通过 UserDefaults 保存悬浮球坐标和展开窗口尺寸。
- **登录状态持久化**：使用 `WKWebsiteDataStore.default()`，网站 Cookie 和会话由 WebKit 管理。
- **加载失败重试**：显示加载错误，并提供重新加载操作。
- **站内导航和外部链接处理**：ChatGPT / OpenAI 与常见身份认证页面在应用内打开；其他主框架网页链接交给系统默认浏览器。
- **原生技术栈**：Swift、SwiftUI、AppKit 和 WebKit。

## 运行环境

- macOS
- Xcode（建议使用当前受支持的稳定版本）
- Swift
- WebKit

> 当前仓库提供单个 Swift 源文件 `AppMain`，尚未包含可直接打开的 Xcode 工程文件。最低 macOS 版本尚未经过验证和声明。

## 安装与运行

1. 克隆或下载本项目。
2. 在 Xcode 中创建一个 macOS App 工程。
3. 将仓库中的 `AppMain` 文件加入工程，并确保它作为应用入口文件参与编译。
4. 确认应用入口为 `ChatFloatApp`，设置 Bundle Identifier 和代码签名。
5. 选择 My Mac 作为运行目标并运行。
6. 首次打开 ChatGPT 时，根据页面提示登录。

## 使用方法

1. 启动应用后，屏幕上会出现蓝色悬浮球。
2. 点击悬浮球展开 ChatGPT。
3. 在悬浮球模式下拖动悬浮球；展开后拖动顶部 ChatFloat 标题区域移动窗口。
4. 使用 macOS 窗口缩放交互调整展开窗口大小。
5. 点击右上角的减号按钮收起窗口。
6. 应用会记住悬浮球位置和展开窗口尺寸。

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
| `FloatingRootView` | 悬浮球与展开内容切换 |
| `FloatingBallNSView` | 悬浮球绘制、点击和拖动事件 |

## 隐私与安全

- 应用加载官方 ChatGPT 网站：<https://chatgpt.com/>
- 使用 WebKit 默认网站数据存储；登录 Cookie 和网页数据由 WebKit 管理。
- 当前源码没有自行实现 ChatGPT API 调用，也没有发现主动上传用户对话或遥测数据的代码路径。
- ChatGPT 登录状态受网站认证策略影响，不能保证永久有效。
- 应用内导航允许 ChatGPT / OpenAI 域名及列出的常见身份认证域名；其他主框架网页地址交由系统浏览器打开。
- 不要在不可信设备上登录个人账号。

> 域名白名单可能需要随着官方登录流程变化而维护。不要将不受信任的网页加入应用内白名单。

## 当前限制与后续工作

- 尚未提供正式的 Xcode 工程文件和可复现的 Release 构建流程。
- 尚未在不同 macOS 版本、不同屏幕缩放比例和多显示器组合上完成运行验证。
- 尚无自动化 UI 测试和 CI 构建。
- 全局快捷键和设置界面尚未实现。
- OAuth 登录可能随身份提供商流程变化，需要在实际环境中验证。

## 参与贡献

欢迎提交 Issue 和 Pull Request。提交问题时建议附上 macOS 版本、Mac 芯片型号、复现步骤、预期与实际行为，以及不包含账号凭据的相关日志或截图。

## 许可证

MIT License

---

**ChatFloat** — 让 ChatGPT 更方便地融入 macOS 工作流。
