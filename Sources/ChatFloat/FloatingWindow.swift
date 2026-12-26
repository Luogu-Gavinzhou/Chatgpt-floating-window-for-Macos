// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import SwiftUI

struct WindowLayout {
    static let ballSize = CGSize(width: 32, height: 32)
    let visible: CGRect

    var maximumSize: CGSize {
        CGSize(width: min(1100, visible.width), height: min(900, visible.height))
    }

    var minimumSize: CGSize {
        CGSize(width: min(340, maximumSize.width), height: min(280, maximumSize.height))
    }

    func expandedSize(_ preferred: CGSize) -> CGSize {
        CGSize(width: min(max(preferred.width, minimumSize.width), maximumSize.width),
               height: min(max(preferred.height, minimumSize.height), maximumSize.height))
    }

    func frame(origin: CGPoint, size: CGSize, allowBelowScreen: Bool = false) -> CGRect {
        let x = max(visible.minX, min(origin.x, visible.maxX - size.width))
        let y = min(origin.y, visible.maxY - size.height)
        return CGRect(origin: CGPoint(x: x, y: allowBelowScreen ? y : max(visible.minY, y)), size: size)
    }

    func placedFrame(_ position: Placement, size: CGSize, fallback: CGPoint) -> CGRect {
        let left = visible.minX + 16
        let right = visible.maxX - size.width - 16
        let top = visible.maxY - size.height - 16
        let bottom = visible.minY + 16
        let origin: CGPoint
        switch position {
        case .automatic: origin = fallback
        case .center:
            origin = CGPoint(x: floor(visible.midX - size.width / 2), y: floor(visible.midY - size.height / 2))
        case .topLeft: origin = CGPoint(x: left, y: top)
        case .topRight: origin = CGPoint(x: right, y: top)
        case .bottomLeft: origin = CGPoint(x: left, y: bottom)
        case .bottomRight: origin = CGPoint(x: right, y: bottom)
        }
        return frame(origin: origin, size: size)
    }

    func expandedFrame(around ball: CGRect, preferred: CGSize, position: Placement = .automatic) -> CGRect {
        let size = expandedSize(preferred)
        let gap: CGFloat = 8
        var origin = CGPoint(x: ball.midX - size.width / 2, y: ball.midY - size.height / 2)
        // 有空间时把聊天窗口放在球旁边，避免挡住网页。
        if ball.maxX + gap + size.width <= visible.maxX {
            origin.x = ball.maxX + gap
        } else if ball.minX - gap - size.width >= visible.minX {
            origin.x = ball.minX - gap - size.width
        } else if ball.maxY + gap + size.height <= visible.maxY {
            origin.y = ball.maxY + gap
        } else if ball.minY - gap - size.height >= visible.minY {
            origin.y = ball.minY - gap - size.height
        }
        return placedFrame(position, size: size, fallback: origin)
    }
}

final class ChatFloatPanel: NSPanel {
    override var canBecomeKey: Bool { !styleMask.contains(.nonactivatingPanel) }
    override var canBecomeMain: Bool { canBecomeKey }

    convenience init(frame: CGRect, isBall: Bool) {
        // 只有悬浮球不激活应用。聊天窗口需要正常的输入法上下文来组词和选字。
        let style: NSWindow.StyleMask = isBall
            ? [.borderless, .nonactivatingPanel]
            : [.borderless, .resizable]
        self.init(contentRect: frame, styleMask: style, backing: .buffered, defer: false)
        isFloatingPanel = true
        level = isBall ? .init(rawValue: NSWindow.Level.floating.rawValue + 1) : .floating
        becomesKeyOnlyIfNeeded = isBall
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [
            .canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .stationary
        ]
        // 默认聊天窗口使用不透明背景。启用圆角后再切换到透明背景。
        isOpaque = !isBall
        backgroundColor = isBall ? .clear : .windowBackgroundColor
        animationBehavior = .none
        hasShadow = true
        isMovableByWindowBackground = false
        title = isBall ? "ChatFloat 悬浮球" : "ChatFloat"
    }

    func host<Content: View>(_ content: Content) {
        // NSHostingView 直接作为 contentView 时会重写窗口的 minSize/maxSize。
        let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
        let host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        contentView = container
    }

    func applyAppearance(_ options: WindowOptions) {
        if appearance != options.theme.appearance { appearance = options.theme.appearance }
        if alphaValue != options.alpha { alphaValue = options.alpha }
        if hasShadow != options.shadow { hasShadow = options.shadow }
        guard (contentView?.layer?.cornerRadius ?? 0) != options.radius else { return }
        let rounded = options.radius > 0
        isOpaque = !rounded
        backgroundColor = rounded ? .clear : .windowBackgroundColor
        if rounded { contentView?.wantsLayer = true }
        contentView?.layer?.cornerRadius = options.radius
        contentView?.layer?.masksToBounds = rounded
        invalidateShadow()
    }
}

@MainActor
final class ChatFloatWindowController: NSWindowController, NSWindowDelegate {
    let state: FloatingState
    let ballPanel: ChatFloatPanel
    private var isAdjusting = false
    private var isLiveResizing = false
    private var dragPointer: CGPoint?
    private let settingsWindow = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                                          backing: .buffered, defer: false)
    private var hideTask: Task<Void, Never>?

    init(state: FloatingState) {
        self.state = state
        let layout = Self.layout(at: state.ballOrigin)
        let options = state.preferences.window
        let ball = layout.placedFrame(options.ballPlacement, size: WindowLayout.ballSize, fallback: state.ballOrigin)
        ballPanel = ChatFloatPanel(frame: ball, isBall: true)
        let frame = layout.expandedFrame(around: ball, preferred: state.expandedSize, position: options.chatPlacement)
        let chat = ChatFloatPanel(frame: frame, isBall: false)
        super.init(window: chat)

        ballPanel.host(FloatingBallView(controller: self))
        ballPanel.minSize = WindowLayout.ballSize
        ballPanel.maxSize = WindowLayout.ballSize
        chat.delegate = self
        // 首次点击再挂载网页视图，收起窗口时保留同一个视图和草稿。
        chat.contentView = nil
        // 设置窗口与两个面板一起创建，首次打开时才构建设置界面。
        settingsWindow.contentView = nil
        settingsWindow.title = "ChatFloat 设置"
        settingsWindow.isReleasedWhenClosed = false
        settingsWindow.hidesOnDeactivate = true
        settingsWindow.level = .init(rawValue: ballPanel.level.rawValue + 1)
        settingsWindow.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary]
        settingsWindow.appearance = options.theme.appearance
        state.preferences.onWindowChange = { [weak self] previous, next in
            self?.updateSettings(from: previous, to: next)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        NotificationCenter.default.addObserver(self, selector: #selector(resignedActive),
            name: NSApplication.didResignActiveNotification, object: NSApp)
        NotificationCenter.default.addObserver(self, selector: #selector(becameActive),
            name: NSApplication.didBecomeActiveNotification, object: NSApp)
    }

    required init?(coder: NSCoder) { nil }

    private static func layout(at point: CGPoint, fallback: NSScreen? = nil) -> WindowLayout {
        let screen = NSScreen.screens.first { $0.frame.contains(point) }
            ?? fallback ?? NSScreen.main ?? NSScreen.screens.first
        return WindowLayout(visible: screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 768))
    }

    private func applyChatFrame(_ frame: CGRect, layout: WindowLayout) {
        guard let panel = window else { return }
        isAdjusting = true
        defer { isAdjusting = false }
        if panel.maxSize != layout.maximumSize { panel.maxSize = layout.maximumSize }
        if panel.minSize != layout.minimumSize { panel.minSize = layout.minimumSize }
        if panel.frame.size != frame.size {
            panel.setFrame(frame, display: true)
        } else if panel.frame.origin != frame.origin {
            panel.setFrameOrigin(frame.origin)
        }
    }

    func showBall() {
        ballPanel.orderFrontRegardless()
    }

    private func positionChat() {
        let ball = ballPanel.frame
        let layout = Self.layout(at: ball.origin, fallback: ballPanel.screen)
        let frame = layout.expandedFrame(around: ball, preferred: state.expandedSize,
                                         position: state.preferences.window.chatPlacement)
        applyChatFrame(frame, layout: layout)
    }

    func expand() {
        guard let panel = window as? ChatFloatPanel else { return }
        hideTask?.cancel()
        positionChat()
        if panel.contentView == nil {
            panel.host(ChatPanelView(controller: self))
            panel.applyAppearance(state.preferences.window)
        }
        if !state.isExpanded { state.isExpanded = true }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if !ballPanel.isVisible { showBall() }
    }

    func collapse() {
        hideTask?.cancel()
        if let filePicker = window?.attachedSheet as? NSOpenPanel {
            window?.endSheet(filePicker, returnCode: .cancel)
        }
        window?.orderOut(nil)
        state.isExpanded = false
    }

    func toggleChat() {
        if state.isExpanded { collapse() } else { expand() }
    }

    @objc private func becameActive(_ notification: Notification) {
        hideTask?.cancel()
    }

    @objc private func resignedActive(_ notification: Notification) {
        hideTask?.cancel()
        let policy = state.preferences.window.autoHide
        // 系统文件选择器可能临时接管焦点。附属窗口关闭前保留聊天窗口。
        guard state.isExpanded, window?.attachedSheet == nil, policy != .never else { return }
        if policy == .immediately {
            collapse()
            return
        }
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(policy.rawValue))
            guard !Task.isCancelled, !NSApp.isActive, self?.window?.attachedSheet == nil else { return }
            self?.collapse()
        }
    }

    func moveWindow(_ panel: NSWindow, to origin: CGPoint, pointer: CGPoint) {
        dragPointer = pointer
        // 拖动期间允许跨越拼接屏幕的边界，松手后再按指针所在屏幕约束。
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
    }

    func finishDrag(_ panel: NSWindow) {
        guard let pointer = dragPointer else { return }
        dragPointer = nil
        let layout = Self.layout(at: pointer, fallback: panel.screen)
        if panel === ballPanel {
            let frame = layout.frame(origin: panel.frame.origin, size: WindowLayout.ballSize)
            if ballPanel.frame.origin != frame.origin { ballPanel.setFrameOrigin(frame.origin) }
            state.ballOrigin = frame.origin
        } else {
            fitChat(to: layout)
        }
    }

    private func fitChat(to layout: WindowLayout) {
        guard let panel = window, state.isExpanded, !isAdjusting else { return }
        let size = layout.expandedSize(state.expandedSize)
        let frame = layout.frame(origin: panel.frame.origin, size: size, allowBelowScreen: true)
        applyChatFrame(frame, layout: layout)
    }

    func windowWillStartLiveResize(_ notification: Notification) {
        isLiveResizing = true
    }

    func windowDidResize(_ notification: Notification) {
        guard !isLiveResizing else { return }
        saveExpandedSize()
    }

    private func saveExpandedSize() {
        guard state.isExpanded, !isAdjusting, let panel = window else { return }
        state.expandedSize = panel.frame.size
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        // 连续缩放期间只让 AppKit 调整窗口，结束后按最终尺寸保存和定位。
        isLiveResizing = false
        saveExpandedSize()
        fitChatOnCurrentScreen()
    }

    private func fitChatOnCurrentScreen() {
        guard let panel = window else { return }
        let title = CGPoint(x: panel.frame.midX, y: panel.frame.maxY - 17)
        fitChat(to: Self.layout(at: title, fallback: panel.screen))
    }

    @objc private func screensChanged(_ notification: Notification) {
        let origin = ballPanel.frame.origin
        let layout = Self.layout(at: origin, fallback: ballPanel.screen)
        let ball = layout.frame(origin: origin, size: WindowLayout.ballSize)
        ballPanel.setFrameOrigin(ball.origin)
        fitChatOnCurrentScreen()
    }

    private func updateSettings(from previous: WindowOptions, to options: WindowOptions) {
        if previous.autoHide != options.autoHide { hideTask?.cancel() }
        if previous.ballPlacement != options.ballPlacement {
            let layout = Self.layout(at: state.ballOrigin)
            let frame = layout.placedFrame(options.ballPlacement, size: WindowLayout.ballSize, fallback: state.ballOrigin)
            ballPanel.setFrameOrigin(frame.origin)
        }
        if state.isExpanded && (previous.chatPlacement != options.chatPlacement ||
                                previous.ballPlacement != options.ballPlacement) {
            positionChat()
        }
        if previous.theme != options.theme { settingsWindow.appearance = options.theme.appearance }
        if let panel = window as? ChatFloatPanel, panel.contentView != nil {
            panel.applyAppearance(options)
        }
    }

    func showSettings() {
        if settingsWindow.contentView == nil {
            let view = SettingsView(preferences: state.preferences) { [weak settingsWindow] in
                settingsWindow?.close()
            }
            settingsWindow.contentView = NSHostingView(rootView: view)
            let availableHeight = (NSScreen.main?.visibleFrame.height ?? 720) - 48
            settingsWindow.setContentSize(NSSize(width: 476, height: min(660, availableHeight)))
            settingsWindow.center()
        }
        settingsWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
