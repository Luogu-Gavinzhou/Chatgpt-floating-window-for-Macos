// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import SwiftUI
import WebKit

enum WebRoute: Equatable {
    case inApp, browser, blocked

    static func route(for url: URL, mainFrame: Bool) -> WebRoute {
        let scheme = url.scheme?.lowercased()
        if !mainFrame, scheme == "about" || scheme == "blob" || scheme == "data" {
            return .inApp
        }
        guard scheme == "http" || scheme == "https",
              let host = url.host?.lowercased(), !host.isEmpty,
              url.user == nil, url.password == nil else { return .blocked }

        // 跨域子框架（例如登录验证）仍由 WebKit 处理，不弹出浏览器。
        guard mainFrame else { return .inApp }
        guard scheme == "https", url.port == nil || url.port == 443 else { return .browser }

        let trusted = ["chatgpt.com", "openai.com"].contains {
            host == $0 || host.hasSuffix("." + $0)
        }
        let identityProviders = [
            "accounts.google.com", "appleid.apple.com",
            "login.microsoftonline.com", "login.live.com"
        ]
        return trusted || identityProviders.contains(host) ? .inApp : .browser
    }
}

// Xcode 15 的 WebKit SDK 尚未给两个代理协议标注主线程隔离。
#if compiler(>=6.0)
@MainActor
#endif
final class WebViewStore: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    enum Phase: Equatable {
        case idle, loading, loaded, failed(String)
    }

    static let shared = WebViewStore()
    private static let home = URL(string: "https://chatgpt.com/")!

    let webView: WKWebView
    @Published private(set) var phase: Phase = .idle

    private var activeNavigation: WKNavigation?
    private let openExternally: (URL) -> Void

    init(
        webView: WKWebView? = nil,
        openExternally: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        self.openExternally = openExternally
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        self.webView = webView ?? WKWebView(frame: .zero, configuration: configuration)
        super.init()
        self.webView.navigationDelegate = self
        self.webView.uiDelegate = self
        self.webView.allowsBackForwardNavigationGestures = true
    }

    func loadIfNeeded() {
        guard phase == .idle else { return }
        load(URLRequest(url: Self.home))
    }

    func retryLoading() {
        // 从首页重新进入，避免重放登录表单或一次性 OAuth 回调。
        load(URLRequest(url: Self.home, cachePolicy: .reloadIgnoringLocalCacheData))
    }

    private func load(_ request: URLRequest) {
        activeNavigation = webView.load(request)
        phase = activeNavigation == nil ? .failed("无法开始加载网页。") : .loading
    }

    private func allowInApp(_ url: URL?, mainFrame: Bool) -> Bool {
        guard let url else { return false }
        switch WebRoute.route(for: url, mainFrame: mainFrame) {
        case .inApp:
            return true
        case .browser:
            openExternally(url)
            return false
        case .blocked:
            return false
        }
    }

    @MainActor
    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        // target="_blank" 统一交给下面的 UI 代理，避免同一链接打开两次。
        guard let target = action.targetFrame else {
            guard let url = action.request.url else { return .cancel }
            return WebRoute.route(for: url, mainFrame: true) == .blocked ? .cancel : .allow
        }
        return allowInApp(action.request.url, mainFrame: target.isMainFrame) ? .allow : .cancel
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if allowInApp(action.request.url, mainFrame: true) {
            load(action.request)
        }
        return nil
    }

    @MainActor
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        guard let window = webView.window, window.isVisible, window.attachedSheet == nil else {
            completionHandler(nil)
            return
        }

        let panel = NSOpenPanel()
        panel.canChooseFiles = !parameters.allowsDirectories
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.prompt = "添加"
        // 将系统选择窗口附在聊天窗口上，使其出现在同一个桌面。
        panel.beginSheetModal(for: window) { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }

    @MainActor
    func webView(
        _ webView: WKWebView,
        decidePolicyFor response: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        // 重定向后的最终地址也需要检查。保留站点自己的登录和验证页面。
        if response.isForMainFrame {
            guard allowInApp(response.response.url, mainFrame: true), response.canShowMIMEType else {
                finishCancellation()
                return .cancel
            }
            if let http = response.response as? HTTPURLResponse,
               (500...599).contains(http.statusCode) || http.statusCode == 429 {
                phase = .failed("服务器暂时不可用（HTTP \(http.statusCode)）。请稍后重试。")
                return .cancel
            }
        }
        return response.canShowMIMEType ? .allow : .cancel
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        activeNavigation = navigation
        phase = .loading
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard phase == .loading, navigation === activeNavigation else { return }
        phase = .loaded
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleFailure(navigation, error: error as NSError)
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        handleFailure(navigation, error: error as NSError)
    }

    private func handleFailure(_ navigation: WKNavigation?, error: NSError) {
        // 新导航开始后，旧请求的取消或失败回调不应覆盖新页面。
        guard phase == .loading, navigation === activeNavigation else { return }
        if (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
            || (error.domain == "WebKitErrorDomain" && error.code == 102) {
            finishCancellation()
        } else {
            phase = .failed(error.localizedDescription)
        }
    }

    private func finishCancellation() {
        phase = webView.backForwardList.currentItem == nil ? .failed("网页加载已取消。") : .loaded
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        phase = .failed("网页进程已退出，请重新加载。")
    }
}

private struct PersistentWebView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

@MainActor
struct WebContentView: View {
    @ObservedObject private var store = WebViewStore.shared

    var body: some View {
        ZStack {
            PersistentWebView(webView: store.webView)

            if store.phase == .loading {
                ProgressView("正在加载 ChatGPT…")
                    .padding(12)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .allowsHitTesting(false)
            }

            if case let .failed(error) = store.phase {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)

                    Text("网页加载失败").font(.headline)

                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .textSelection(.enabled)
                        .frame(maxWidth: 360)

                    Button("重新加载") { store.retryLoading() }
                        .keyboardShortcut(.defaultAction)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.regularMaterial)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { store.loadIfNeeded() }
    }
}
