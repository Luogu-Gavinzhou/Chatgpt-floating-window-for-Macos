// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import Combine
import WebKit
import XCTest
@testable import ChatFloat

final class WindowTests: XCTestCase {
    @MainActor
    private func isOnScreen(_ window: NSWindow) async throws -> Bool {
        // isVisible 在窗口只出现在其他空间时也可能为 true。等待窗口服务器完成排序。
        for _ in 0..<50 {
            let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                     kCGNullWindowID) as? [[String: Any]]
            if window.isOnActiveSpace, windows?.contains(where: {
                $0[kCGWindowNumber as String] as? Int == window.windowNumber
            }) == true {
                return true
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @MainActor
    func testFilePickerStaysVisibleUntilChatIsCollapsed() async throws {
        let app = NSApplication.shared
        let previousPolicy = app.activationPolicy()
        defer { app.setActivationPolicy(previousPolicy) }
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = FloatingState(defaults: defaults)
        state.preferences.window.autoHide = .immediately
        let controller = ChatFloatAppDelegate.makeController(state: state)
        let chat = try XCTUnwrap(controller.window)
        let view = WKWebView(frame: .zero)
        let store = WebViewStore(webView: view)
        chat.contentView = view
        controller.expand()
        defer {
            controller.collapse()
            controller.ballPanel.orderOut(nil)
        }

        let canceled = expectation(description: "WebKit selection canceled")
        store.webView(view, runOpenPanelWith: WKOpenPanelParameters(), initiatedByFrame: WKFrameInfo()) { urls in
            XCTAssertNil(urls)
            canceled.fulfill()
        }
        let picker = try XCTUnwrap(chat.attachedSheet as? NSOpenPanel)
        XCTAssertTrue(picker.canChooseFiles)
        XCTAssertFalse(picker.canChooseDirectories)
        let displayed = try await isOnScreen(picker)
        XCTAssertTrue(displayed)

        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: app)
        XCTAssertTrue(chat.isVisible)
        XCTAssertTrue(chat.attachedSheet === picker)
        controller.collapse()
        await fulfillment(of: [canceled], timeout: 2)
        XCTAssertNil(chat.attachedSheet)
        XCTAssertFalse(chat.isVisible)
    }

    @MainActor
    func testRightClickOpensSettingsOnTheBallsSpace() async throws {
        let app = NSApplication.shared
        let previousPolicy = app.activationPolicy()
        defer { app.setActivationPolicy(previousPolicy) }
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let controller = ChatFloatAppDelegate.makeController(state: FloatingState(defaults: defaults))
        let ball = controller.ballPanel
        controller.showBall()
        defer { ball.orderOut(nil) }
        ball.contentView?.layoutSubtreeIfNeeded()
        for type in [NSEvent.EventType.rightMouseDown, .rightMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: CGPoint(x: 16, y: 16), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: ball.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            ))
            ball.sendEvent(event)
        }
        let settings = try XCTUnwrap(app.windows.first { $0.title == "ChatFloat 设置" && $0.isVisible })
        defer { settings.close() }
        let displayed = try await isOnScreen(settings)
        XCTAssertTrue(displayed)
        XCTAssertFalse(controller.state.isExpanded)
        XCTAssertTrue(ball.isOnActiveSpace)
    }

    @MainActor
    func testOnlyChatCanActivateTheAppForTextInput() async {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let chat = ChatFloatPanel(frame: frame, isBall: false)
        let ball = ChatFloatPanel(frame: CGRect(origin: .zero, size: WindowLayout.ballSize), isBall: true)

        XCTAssertFalse(chat.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(chat.canBecomeKey)
        XCTAssertTrue(chat.canBecomeMain)
        XCTAssertFalse(chat.becomesKeyOnlyIfNeeded)
        XCTAssertTrue(ball.styleMask.contains(.nonactivatingPanel))
        XCTAssertFalse(ball.canBecomeKey)
        XCTAssertFalse(ball.canBecomeMain)
    }

    func testSecondaryDisplayWithNegativeCoordinates() {
        let visible = CGRect(x: -1600, y: -300, width: 1600, height: 900)
        let layout = WindowLayout(visible: visible)
        let ball = layout.frame(origin: CGPoint(x: -3, y: -500), size: WindowLayout.ballSize)
        XCTAssertEqual(ball.origin, CGPoint(x: -32, y: -300))
        let expanded = layout.expandedFrame(around: ball, preferred: CGSize(width: 760, height: 620))
        XCTAssertEqual(expanded.size, CGSize(width: 760, height: 620))
        XCTAssertFalse(expanded.intersects(ball))
        XCTAssertTrue(visible.contains(expanded))
    }

    func testSmallScreenAndHugeSavedSize() {
        let visible = CGRect(x: 0, y: 30, width: 320, height: 240)
        let layout = WindowLayout(visible: visible)
        XCTAssertEqual(layout.minimumSize, visible.size)
        XCTAssertEqual(layout.maximumSize, visible.size)
        let huge = CGSize(width: 6000, height: 4000)
        XCTAssertEqual(layout.expandedFrame(around: .zero, preferred: huge), visible)
    }

    @MainActor
    func testLiveResizePersistsOnlyTheFinalSize() async throws {
        _ = NSApplication.shared
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = FloatingState(defaults: defaults)
        let initial = CGSize(width: 420, height: 310)
        state.expandedSize = initial
        let controller = ChatFloatWindowController(state: state)
        let panel = try XCTUnwrap(controller.window)
        state.isExpanded = true
        controller.windowWillStartLiveResize(Notification(name: NSWindow.willStartLiveResizeNotification, object: panel))
        for width in 421...460 {
            panel.setContentSize(CGSize(width: width, height: 320))
        }
        XCTAssertEqual(state.expandedSize, initial)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: panel))
        XCTAssertEqual(state.expandedSize, CGSize(width: 460, height: 320))
        XCTAssertEqual(panel.frame.size, state.expandedSize)
        panel.setContentSize(initial)
        XCTAssertEqual(state.expandedSize, initial)
    }

    @MainActor
    func testInvalidPreferencesAndValidZeroCoordinates() async throws {
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(0, forKey: "ballX")
        defaults.set(-280, forKey: "ballY")
        defaults.set(-1, forKey: "expandedWidth")
        defaults.set(Double.infinity, forKey: "expandedHeight")
        let state = FloatingState(defaults: defaults)
        XCTAssertEqual(state.ballOrigin, CGPoint(x: 0, y: -280))
        XCTAssertEqual(state.expandedSize, CGSize(width: 760, height: 620))
    }

    @MainActor
    func testBallStaysVisibleAndRecallsChatWithoutLosingSize() async throws {
        _ = NSApplication.shared
        let visible = try XCTUnwrap(NSScreen.main?.visibleFrame)
        try XCTSkipIf(visible.width < 600 || visible.height < 450, "Requires a 600 × 450 desktop")
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = FloatingState(defaults: defaults)
        state.ballOrigin = CGPoint(x: visible.minX + 80, y: visible.minY + 150)
        let previousPolicy = NSApp.activationPolicy()
        defer { NSApp.setActivationPolicy(previousPolicy) }
        let controller = ChatFloatAppDelegate.makeController(state: state)
        XCTAssertEqual(NSApp.activationPolicy(), .accessory)
        let panel = try XCTUnwrap(controller.window as? ChatFloatPanel)
        let ball = controller.ballPanel
        panel.alphaValue = 0.01
        ball.alphaValue = 0.01
        defer {
            panel.orderOut(nil)
            ball.orderOut(nil)
        }

        // 以本地 HTML 预加载同一网页视图，测试不访问网络。
        let store = WebViewStore.shared
        let ready = expectation(description: "Local page loaded")
        let subscription = store.$phase.first(where: { $0 == .loaded }).sink { _ in ready.fulfill() }
        defer { subscription.cancel() }
        store.webView.loadHTMLString("<textarea>draft</textarea>", baseURL: URL(string: "https://chatgpt.com/"))
        await fulfillment(of: [ready], timeout: 10)
        XCTAssertEqual(store.phase, .loaded)

        controller.showBall()
        XCTAssertTrue(ball.isVisible)
        XCTAssertFalse(panel.isVisible)
        XCTAssertFalse(ball.isOpaque)
        XCTAssertTrue(panel.isOpaque)
        XCTAssertFalse(ball.styleMask.contains(.resizable))
        XCTAssertEqual(ball.maxSize, WindowLayout.ballSize)
        XCTAssertEqual(panel.level, .floating)
        XCTAssertGreaterThan(ball.level.rawValue, panel.level.rawValue)
        for window in [ball, panel] {
            XCTAssertFalse(window.hidesOnDeactivate)
            XCTAssertTrue(window.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]))
        }

        ball.contentView?.layoutSubtreeIfNeeded()
        let center = CGPoint(x: 16, y: 16)
        let surface = try XCTUnwrap(ball.contentView?.hitTest(center) as? DragSurfaceView)
        XCTAssertTrue(surface.accessibilityPerformPress())
        panel.contentView?.layoutSubtreeIfNeeded()
        let openedOnScreen = try await isOnScreen(panel)
        XCTAssertTrue(openedOnScreen)
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(ball.isVisible)
        XCTAssertEqual(ball.frame, CGRect(origin: state.ballOrigin, size: WindowLayout.ballSize))
        XCTAssertTrue(panel.styleMask.contains(.resizable))
        XCTAssertTrue(panel.canBecomeKey)
        let layout = WindowLayout(visible: visible)
        XCTAssertEqual(panel.maxSize, layout.maximumSize)

        let smaller = CGSize(width: 410, height: 320)
        panel.setContentSize(smaller)
        let below = CGPoint(x: visible.minX + 110, y: visible.minY - smaller.height + 30)
        let pointer = CGPoint(x: below.x + 20, y: visible.minY + 12)
        controller.moveWindow(panel, to: below, pointer: pointer)
        XCTAssertEqual(panel.frame.origin, below)
        controller.finishDrag(panel)
        XCTAssertEqual(panel.frame.origin, below)
        XCTAssertEqual(ball.frame.origin, state.ballOrigin)
        controller.windowDidEndLiveResize(Notification(name: NSWindow.didEndLiveResizeNotification, object: panel))
        XCTAssertEqual(panel.frame.origin, below)

        let movedBall = CGPoint(x: visible.maxX - 60, y: visible.minY + 100)
        controller.moveWindow(ball, to: movedBall, pointer: movedBall)
        controller.finishDrag(ball)
        XCTAssertEqual(ball.frame.origin, movedBall)
        XCTAssertEqual(panel.frame.origin, below)

        // 已展开时再次点击悬浮球，应找回同一窗口并保留上次调整的尺寸。
        let hidden = CGPoint(x: below.x, y: visible.minY - smaller.height - 5)
        controller.moveWindow(panel, to: hidden, pointer: pointer)
        controller.finishDrag(panel)
        XCTAssertFalse(visible.intersects(panel.frame))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: center, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: ball.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
            ))
            ball.sendEvent(event)
        }
        let recalledOnScreen = try await isOnScreen(panel)
        XCTAssertTrue(recalledOnScreen)
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.frame, layout.expandedFrame(around: ball.frame, preferred: smaller))
        XCTAssertTrue(visible.contains(panel.frame))
        XCTAssertTrue(store.webView.window === panel)
        controller.collapse()
        XCTAssertFalse(panel.isVisible)
        XCTAssertTrue(ball.isVisible)
        XCTAssertEqual(ball.frame, CGRect(origin: movedBall, size: WindowLayout.ballSize))
        controller.expand()
        XCTAssertEqual(panel.frame.size, smaller)
        XCTAssertGreaterThan(panel.maxSize.width, smaller.width)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        XCTAssertEqual(panel.frame.size, smaller)
        let larger = CGSize(width: 540, height: 370)
        panel.setContentSize(larger)
        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        XCTAssertTrue(panel.isVisible)
        state.preferences.window.chatPlacement = .center
        state.preferences.window.opacity = 70
        state.preferences.window.cornerRadius = 12
        XCTAssertEqual(panel.frame, layout.expandedFrame(around: ball.frame, preferred: larger, position: .center))
        XCTAssertEqual(panel.alphaValue, 0.7, accuracy: 0.001)
        XCTAssertEqual(panel.contentView?.layer?.cornerRadius, 12)
        XCTAssertEqual(ball.alphaValue, 0.01, accuracy: 0.001)
        state.preferences.window.autoHide = .immediately
        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        XCTAssertFalse(panel.isVisible)
        XCTAssertTrue(ball.isVisible)
        XCTAssertFalse(state.isExpanded)
        XCTAssertTrue(store.webView.window === panel)

        let restored = FloatingState(defaults: defaults)
        XCTAssertEqual(restored.ballOrigin, movedBall)
        XCTAssertEqual(restored.expandedSize, larger)
        XCTAssertFalse(restored.isExpanded)
        XCTAssertEqual(store.phase, .loaded)
    }
}
