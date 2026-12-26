// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import ServiceManagement
import XCTest
@testable import ChatFloat

private final class TestLoginService: LoginService {
    var status = SMAppService.Status.notRegistered
    var needsApproval = false
    var fails = false

    func register() throws {
        if fails { throw CocoaError(.fileReadNoPermission) }
        status = needsApproval ? .requiresApproval : .enabled
    }

    func unregister() throws {
        if fails { throw CocoaError(.fileWriteNoPermission) }
        status = .notRegistered
    }
}

final class SettingsTests: XCTestCase {
    @MainActor
    func testLoginItemReflectsSystemApprovalAndErrors() async {
        let service = TestLoginService()
        let login = LoginItem(service: service)
        XCTAssertFalse(login.registered)
        service.needsApproval = true
        login.setEnabled(true)
        XCTAssertTrue(login.registered)
        XCTAssertEqual(login.status, .requiresApproval)
        service.status = .enabled
        login.refresh()
        XCTAssertEqual(login.status, .enabled)
        service.fails = true
        login.setEnabled(false)
        XCTAssertNotNil(login.error)
        XCTAssertTrue(login.registered)
        service.fails = false
        login.setEnabled(false)
        XCTAssertNil(login.error)
        XCTAssertFalse(login.registered)
        service.fails = true
        login.setEnabled(true)
        XCTAssertFalse(login.registered)
        XCTAssertNotNil(login.error)
    }

    @MainActor
    func testOptionsAndShortcutPersistIndependently() async throws {
        let suite = "ChatFloatTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        XCTAssertEqual(preferences.window.autoHide, .never)
        XCTAssertEqual(preferences.window.theme, .system)
        XCTAssertFalse(preferences.shortcut.enabled)
        let options = WindowOptions(theme: .dark, opacity: 60, cornerRadius: 18, shadow: false,
                                    ballPlacement: .bottomRight, chatPlacement: .center, autoHide: .afterTen)
        preferences.window = options
        let key = Shortcut(flags: Shortcut.modifiers[1].flags, code: Shortcut.keys[1].code)
        preferences.updateShortcut(key)
        preferences.updateShortcut(Shortcut(flags: 0, code: -1))
        XCTAssertNotNil(preferences.shortcutError)
        XCTAssertEqual(preferences.shortcut, key)
        let restored = Preferences(defaults: defaults)
        XCTAssertEqual(restored.window, options)
        XCTAssertEqual(restored.shortcut, key)
        restored.window = WindowOptions()
        XCTAssertEqual(Preferences(defaults: defaults).shortcut, key)
        defaults.set(Data([0]), forKey: "windowOptions")
        defaults.set(try JSONEncoder().encode(Shortcut(enabled: true, flags: 0)), forKey: "globalShortcut")
        let safe = Preferences(defaults: defaults)
        XCTAssertEqual(safe.window, WindowOptions())
        XCTAssertEqual(safe.shortcut, Shortcut())
    }

    func testPlacementsUseTheCurrentDisplayAndFitSmallScreens() {
        let visible = CGRect(x: -1000, y: -200, width: 1000, height: 800)
        let layout = WindowLayout(visible: visible)
        let size = CGSize(width: 400, height: 300)
        let positions: [(Placement, CGPoint)] = [
            (.topLeft, CGPoint(x: -984, y: 284)), (.topRight, CGPoint(x: -416, y: 284)),
            (.bottomLeft, CGPoint(x: -984, y: -184)), (.bottomRight, CGPoint(x: -416, y: -184)),
            (.center, CGPoint(x: -700, y: 50))
        ]
        for (position, point) in positions {
            let frame = layout.expandedFrame(around: .zero, preferred: size, position: position)
            XCTAssertEqual(frame.origin, point)
            XCTAssertEqual(frame.size, size)
            let tiny = CGRect(x: -350, y: 10, width: 250, height: 200)
            XCTAssertEqual(WindowLayout(visible: tiny).expandedFrame(around: .zero, preferred: size,
                                                                    position: position), tiny)
        }
    }

    @MainActor
    func testAppearanceLimitsAndReset() async throws {
        _ = NSApplication.shared
        let panel = ChatFloatPanel(frame: CGRect(x: 0, y: 0, width: 460, height: 420), isBall: false)
        panel.applyAppearance(WindowOptions(theme: .dark, opacity: -5, cornerRadius: 50, shadow: false))
        let layer = try XCTUnwrap(panel.contentView?.layer)
        XCTAssertEqual(layer.cornerRadius, 28)
        XCTAssertTrue(layer.masksToBounds)
        XCTAssertEqual(panel.alphaValue, 0.4, accuracy: 0.001)
        XCTAssertFalse(panel.isOpaque)
        XCTAssertFalse(panel.hasShadow)
        XCTAssertEqual(panel.appearance?.name, .darkAqua)
        panel.applyAppearance(WindowOptions())
        XCTAssertEqual(layer.cornerRadius, 0)
        XCTAssertFalse(layer.masksToBounds)
        XCTAssertTrue(panel.isOpaque)
        XCTAssertTrue(panel.hasShadow)
        XCTAssertEqual(panel.alphaValue, 1)
        XCTAssertNil(panel.appearance)
    }
}
