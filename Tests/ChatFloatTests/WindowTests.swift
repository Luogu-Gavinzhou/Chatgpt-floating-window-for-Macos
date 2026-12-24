import AppKit
import Combine
import WebKit
import XCTest
@testable import ChatFloat

final class WindowTests: XCTestCase {
    func testSecondaryDisplayWithNegativeCoordinates() {
        let visible = CGRect(x: -1600, y: -300, width: 1600, height: 900)
        let layout = WindowLayout(visible: visible)
        let ball = layout.frame(origin: CGPoint(x: -3, y: -500), size: WindowLayout.ballSize)
        XCTAssertEqual(ball.origin, CGPoint(x: -32, y: -300))
        let expanded = layout.expandedFrame(around: ball, preferred: CGSize(width: 760, height: 620))
        XCTAssertEqual(expanded.origin, CGPoint(x: -760, y: -300))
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
    func testPanelRestoresSizeAndBallIndependently() async throws {
        _ = NSApplication.shared
        let visible = try XCTUnwrap(NSScreen.main?.visibleFrame)
        try XCTSkipIf(visible.width < 600 || visible.height < 450, "Requires a 600 × 450 desktop")
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let state = FloatingState(defaults: defaults)
        let controller = ChatFloatWindowController(state: state)
        let panel = try XCTUnwrap(controller.window as? ChatFloatPanel)
        panel.alphaValue = 0.01
        defer { panel.orderOut(nil) }

        // 以本地 HTML 预加载同一网页视图，测试不访问网络。
        let store = WebViewStore.shared
        let ready = expectation(description: "Local page loaded")
        let subscription = store.$phase.first(where: { $0 == .loaded }).sink { _ in ready.fulfill() }
        defer { subscription.cancel() }
        store.webView.loadHTMLString("<textarea>draft</textarea>", baseURL: URL(string: "https://chatgpt.com/"))
        await fulfillment(of: [ready], timeout: 10)
        XCTAssertEqual(store.phase, .loaded)

        panel.orderFrontRegardless()
        XCTAssertEqual(panel.level, .floating)
        XCTAssertFalse(panel.hidesOnDeactivate)
        XCTAssertTrue(panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]))
        XCTAssertFalse(panel.styleMask.contains(.resizable))
        let ball = CGPoint(x: visible.minX + 80, y: visible.minY + 150)
        controller.moveWindow(to: ball, pointer: ball)
        controller.finishDrag()
        controller.expand()
        panel.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(panel.styleMask.contains(.resizable))
        XCTAssertTrue(panel.canBecomeKey)
        XCTAssertEqual(panel.maxSize, WindowLayout(visible: visible).maximumSize)

        let smaller = CGSize(width: 410, height: 320)
        panel.setContentSize(smaller)
        let moved = CGPoint(x: visible.minX + 110, y: visible.minY + 80)
        controller.moveWindow(to: moved, pointer: moved)
        controller.finishDrag()
        XCTAssertEqual(panel.frame.origin, moved)
        controller.collapse()
        XCTAssertEqual(panel.frame, CGRect(origin: ball, size: WindowLayout.ballSize))
        XCTAssertEqual(panel.maxSize, WindowLayout.ballSize)
        controller.expand()
        XCTAssertEqual(panel.frame.size, smaller)
        XCTAssertGreaterThan(panel.maxSize.width, smaller.width)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        XCTAssertEqual(panel.frame.size, smaller)
        let larger = CGSize(width: 540, height: 370)
        panel.setContentSize(larger)
        controller.collapse()

        let restored = FloatingState(defaults: defaults)
        XCTAssertEqual(restored.ballOrigin, ball)
        XCTAssertEqual(restored.expandedSize, larger)
        XCTAssertFalse(restored.isExpanded)
        XCTAssertEqual(store.phase, .loaded)
    }
}
