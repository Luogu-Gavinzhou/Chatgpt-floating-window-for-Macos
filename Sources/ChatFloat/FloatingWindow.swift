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

    func frame(origin: CGPoint, size: CGSize) -> CGRect {
        let x = max(visible.minX, min(origin.x, visible.maxX - size.width))
        let y = max(visible.minY, min(origin.y, visible.maxY - size.height))
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    func expandedFrame(around ball: CGRect, preferred: CGSize) -> CGRect {
        let size = expandedSize(preferred)
        let origin = CGPoint(x: ball.midX - size.width / 2, y: ball.midY - size.height / 2)
        return frame(origin: origin, size: size)
    }
}

final class ChatFloatPanel: NSPanel {
    // 只有展开后才需要接收键盘输入。
    override var canBecomeKey: Bool { styleMask.contains(.resizable) }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class ChatFloatWindowController: NSWindowController, NSWindowDelegate {
    let state: FloatingState
    private var isAdjusting = false
    private var dragPointer: CGPoint?

    init(state: FloatingState) {
        self.state = state
        let layout = Self.layout(at: state.ballOrigin)
        let panel = ChatFloatPanel(
            contentRect: layout.frame(origin: state.ballOrigin, size: WindowLayout.ballSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init(window: panel)

        panel.delegate = self
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [
            .canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .stationary
        ]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = false
        panel.title = "ChatFloat"

        // NSHostingView 直接作为 contentView 时会重写窗口的 minSize/maxSize。
        let container = NSView(frame: NSRect(origin: .zero, size: WindowLayout.ballSize))
        let host = NSHostingView(rootView: FloatingRootView(controller: self))
        host.sizingOptions = []
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        panel.contentView = container
        restoreBall()
        NotificationCenter.default.addObserver(
            self, selector: #selector(fitToScreen(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { nil }

    private static func layout(at point: CGPoint, fallback: NSScreen? = nil) -> WindowLayout {
        let screen = NSScreen.screens.first { $0.frame.contains(point) }
            ?? fallback ?? NSScreen.main ?? NSScreen.screens.first
        return WindowLayout(visible: screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 768))
    }

    private func apply(_ frame: CGRect, layout: WindowLayout) {
        guard let panel = window as? ChatFloatPanel else { return }
        isAdjusting = true
        defer { isAdjusting = false }
        panel.becomesKeyOnlyIfNeeded = !state.isExpanded
        if state.isExpanded {
            panel.styleMask.insert(.resizable)
            // 上限取决于屏幕可用区域，与用户上次保存的尺寸无关。
            panel.maxSize = layout.maximumSize
            panel.minSize = layout.minimumSize
        } else {
            panel.styleMask.remove(.resizable)
            panel.minSize = WindowLayout.ballSize
            panel.maxSize = WindowLayout.ballSize
        }
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }

    private func restoreBall() {
        let layout = Self.layout(at: state.ballOrigin)
        apply(layout.frame(origin: state.ballOrigin, size: WindowLayout.ballSize), layout: layout)
    }

    func expand() {
        guard let panel = window, !state.isExpanded else { return }
        let ball = panel.frame
        let layout = Self.layout(at: ball.origin, fallback: panel.screen)
        state.isExpanded = true
        apply(layout.expandedFrame(around: ball, preferred: state.expandedSize), layout: layout)
        panel.makeKeyAndOrderFront(nil)
    }

    func collapse() {
        guard let panel = window, state.isExpanded else { return }
        state.isExpanded = false
        panel.resignKey()
        restoreBall()
        panel.orderFrontRegardless()
    }

    func moveWindow(to origin: CGPoint, pointer: CGPoint) {
        guard let panel = window else { return }
        dragPointer = pointer
        // 拖动期间允许跨越拼接屏幕的边界，松手后再按指针所在屏幕约束。
        panel.setFrameOrigin(origin)
    }

    func finishDrag() {
        guard let panel = window, let pointer = dragPointer else { return }
        dragPointer = nil
        let layout = Self.layout(at: pointer, fallback: panel.screen)
        let size = state.isExpanded ? layout.expandedSize(state.expandedSize) : WindowLayout.ballSize
        let frame = layout.frame(origin: panel.frame.origin, size: size)
        apply(frame, layout: layout)
        if !state.isExpanded {
            state.ballOrigin = frame.origin
        }
    }

    func windowDidResize(_ notification: Notification) {
        guard state.isExpanded, !isAdjusting, let panel = window else { return }
        state.expandedSize = panel.frame.size
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        fitToScreen(notification)
    }

    @objc private func fitToScreen(_ notification: Notification) {
        guard let panel = window, !isAdjusting else { return }
        guard state.isExpanded else {
            restoreBall()
            return
        }
        let center = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        let layout = Self.layout(at: center, fallback: panel.screen)
        let size = layout.expandedSize(state.expandedSize)
        apply(layout.frame(origin: panel.frame.origin, size: size), layout: layout)
    }
}
