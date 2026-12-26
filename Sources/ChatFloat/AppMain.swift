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
    private var settingsShortcutMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = Self.makeController(state: FloatingState(defaults: .standard))
        self.controller = controller
        controller.state.preferences.startShortcut { [weak controller] in
            controller?.toggleChat()
        }
        settingsShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak controller] event in
            // 辅助应用没有菜单栏。在应用内仍保留 ⌘, 设置快捷键。
            let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
            guard modifiers == .command, event.charactersIgnoringModifiers == ",",
                  let controller else { return event }
            if !event.isARepeat { controller.showSettings() }
            return nil
        }
        controller.showBall()

        // 先显示悬浮球，下一轮主循环只初始化 WebKit，点击展开后才访问网页。
        DispatchQueue.main.async {
            _ = WebViewStore.shared
        }
    }

    static func makeController(state: FloatingState) -> ChatFloatWindowController {
        // 聊天面板和输入法候选框需要加入当前全屏空间。
        // 候选框在组词时才由 macOS 创建，因此需要保持辅助应用身份。
        NSApp.setActivationPolicy(.accessory)
        return ChatFloatWindowController(state: state)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let settingsShortcutMonitor { NSEvent.removeMonitor(settingsShortcutMonitor) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.showBall()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
