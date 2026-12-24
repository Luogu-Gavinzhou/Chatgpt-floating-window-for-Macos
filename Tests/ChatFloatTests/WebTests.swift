// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import Combine
import WebKit
import XCTest
@testable import ChatFloat

private final class RecordingWebView: WKWebView {
    var requests: [URLRequest] = []
    var navigation: WKNavigation?

    override func load(_ request: URLRequest) -> WKNavigation? {
        requests.append(request)
        navigation = loadHTMLString("<html></html>", baseURL: request.url)
        return navigation
    }
}

final class WebTests: XCTestCase {
    func testMainFrameOriginBoundaries() throws {
        let cases: [WebRoute: [String]] = [
            .inApp: [
                "https://ChatGPT.com/", "https://chat.openai.com", "https://auth.openai.com:443/",
                "https://accounts.google.com", "https://appleid.apple.com",
                "https://login.microsoftonline.com", "https://login.live.com"
            ],
            .browser: [
                "https://example.org", "https://notchatgpt.com", "https://openai.com.example.org",
                "https://test.accounts.google.com", "https://chatgpt.com:8443", "http://chatgpt.com"
            ],
            .blocked: [
                "https://chatgpt.com@example.org", "file:///tmp/test", "javascript:void(0)",
                "data:text/html,test", "custom://chatgpt.com"
            ]
        ]
        for (route, addresses) in cases {
            for address in addresses {
                let url = try XCTUnwrap(URL(string: address))
                XCTAssertEqual(WebRoute.route(for: url, mainFrame: true), route, address)
            }
        }
    }

    func testSubframesDoNotOpenBrowser() throws {
        for address in ["https://example.org", "about:blank", "blob:https://example.org/id", "data:,test"] {
            let url = try XCTUnwrap(URL(string: address))
            XCTAssertEqual(WebRoute.route(for: url, mainFrame: false), .inApp, address)
        }
    }

    @MainActor
    func testRetryAndLateCallbacks() async throws {
        _ = NSApplication.shared
        let view = RecordingWebView()
        let store = WebViewStore(webView: view)
        store.loadIfNeeded()
        store.loadIfNeeded()
        XCTAssertEqual(view.requests.count, 1)
        XCTAssertEqual(view.requests.first?.url?.absoluteString, "https://chatgpt.com/")

        let first = try XCTUnwrap(view.navigation)
        store.webView(view, didStartProvisionalNavigation: first)
        store.webView(view, didFailProvisionalNavigation: first, withError: URLError(.notConnectedToInternet))
        guard case .failed = store.phase else { return XCTFail("Missing retry state") }
        store.retryLoading()
        XCTAssertEqual(view.requests.count, 2)
        XCTAssertEqual(view.requests.last?.cachePolicy, .reloadIgnoringLocalCacheData)

        let next = try XCTUnwrap(view.navigation)
        store.webView(view, didStartProvisionalNavigation: next)
        store.webView(view, didFail: first, withError: URLError(.cancelled))
        store.webView(view, didFinish: first)
        XCTAssertEqual(store.phase, .loading)
        store.webView(view, didFinish: next)
        store.loadIfNeeded()
        XCTAssertEqual(store.phase, .loaded)
        XCTAssertEqual(view.requests.count, 2)

        store.webViewWebContentProcessDidTerminate(view)
        store.webView(view, didFinish: next)
        guard case .failed = store.phase else { return XCTFail("Process exit left a blank view") }
        store.retryLoading()
        XCTAssertEqual(store.phase, .loading)
    }

    @MainActor
    func testCancelledInitialLoadAllowsRetry() async throws {
        _ = NSApplication.shared
        let view = RecordingWebView()
        let store = WebViewStore(webView: view)
        store.loadIfNeeded()
        let navigation = try XCTUnwrap(view.navigation)
        store.webView(view, didStartProvisionalNavigation: navigation)
        store.webView(view, didFailProvisionalNavigation: navigation, withError: URLError(.cancelled))
        guard case .failed = store.phase else { return XCTFail("Cancelled initial load has no page") }
        store.retryLoading()
        XCTAssertEqual(store.phase, .loading)
    }

    @MainActor
    func testTrustedPopupReusesWebView() async throws {
        _ = NSApplication.shared
        let view = RecordingWebView()
        let store = WebViewStore(webView: view) { _ in XCTFail("Unexpected browser handoff") }
        let ready = expectation(description: "Local HTML loaded")
        let navigated = expectation(description: "Trusted popup handled")
        let subscription = store.$phase.filter { $0 == .loaded }.sink { _ in
            (view.requests.isEmpty ? ready : navigated).fulfill()
        }
        defer { subscription.cancel() }
        let destination = "https://accounts.google.com/"
        view.loadHTMLString("""
            <a href="\(destination)" target="_blank">Login</a>
            """, baseURL: URL(string: "https://chatgpt.com/"))
        await fulfillment(of: [ready], timeout: 10)
        _ = try await view.evaluateJavaScript("document.querySelector('a').click(); true")
        await fulfillment(of: [navigated], timeout: 5)
        XCTAssertEqual(view.requests.compactMap { $0.url?.absoluteString }, [destination])
    }

    @MainActor
    func testExternalClicksLeaveCurrentPageIntact() async throws {
        _ = NSApplication.shared
        // 使用本地 HTML 触发 WebKit 真实的导航与新窗口回调，不启动浏览器。
        let ready = expectation(description: "Local HTML loaded")
        let opened = expectation(description: "Both external links opened exactly once")
        opened.expectedFulfillmentCount = 2
        var paths: [String] = []
        let store = WebViewStore { url in
            paths.append(url.path)
            opened.fulfill()
        }
        let view = store.webView
        XCTAssertTrue(view.configuration.websiteDataStore.isPersistent)
        let subscription = store.$phase.first(where: { $0 == .loaded }).sink { _ in ready.fulfill() }
        defer { subscription.cancel() }
        let base = try XCTUnwrap(URL(string: "https://chatgpt.com/"))
        view.loadHTMLString("""
            <a id="regular" href="https://example.invalid/a">A</a>
            <a id="popup" href="https://example.invalid/b" target="_blank">B</a>
            """, baseURL: base)
        await fulfillment(of: [ready], timeout: 10)
        _ = try await view.evaluateJavaScript("document.getElementById('regular').click(); true")
        _ = try await view.evaluateJavaScript("document.getElementById('popup').click(); true")
        await fulfillment(of: [opened], timeout: 5)
        XCTAssertEqual(paths.sorted(), ["/a", "/b"])
        XCTAssertEqual(view.url, base)
        XCTAssertEqual(store.phase, .loaded)
    }
}
