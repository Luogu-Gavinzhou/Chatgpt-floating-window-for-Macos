// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import SwiftUI

@main
struct ChatFloatApp: App {
    @NSApplicationDelegateAdaptor(ChatFloatAppDelegate.self)
    private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class ChatFloatAppDelegate: NSObject, NSApplicationDelegate {
    private var controller: ChatFloatWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // SwiftPM 直接运行的可执行文件也需要应用菜单和 Dock 入口。
        NSApp.setActivationPolicy(.regular)
        let controller = ChatFloatWindowController(state: FloatingState(defaults: .standard))
        self.controller = controller
        controller.showBall()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.showBall()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
