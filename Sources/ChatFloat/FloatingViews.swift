// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import SwiftUI

@MainActor
struct FloatingBallView: View {
    private weak var controller: ChatFloatWindowController?
    @ObservedObject private var state: FloatingState

    init(controller: ChatFloatWindowController) {
        self.controller = controller
        self.state = controller.state
    }

    var body: some View {
        Circle()
            .fill(Color(red: 0.12, green: 0.45, blue: 0.95))
            .overlay {
                Text("C")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }
            .overlay {
                DragSurface(controller: controller, isBall: true, isExpanded: state.isExpanded)
            }
    }
}

@MainActor
struct ChatPanelView: View {
    weak var controller: ChatFloatWindowController?

    var body: some View {
        VStack(spacing: 0) {
            Text("ChatFloat")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 34)
                .overlay { DragSurface(controller: controller, isBall: false) }

            WebContentView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// 以按下时的屏幕坐标为基准，避免移动窗口后局部坐标变化造成抖动。
struct WindowDrag {
    let startPointer: NSPoint
    let startOrigin: NSPoint
    private(set) var didDrag = false

    mutating func origin(at pointer: NSPoint) -> NSPoint? {
        let dx = pointer.x - startPointer.x
        let dy = pointer.y - startPointer.y
        guard didDrag || hypot(dx, dy) > 3 else { return nil }
        didDrag = true
        return NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)
    }
}

private struct DragSurface: NSViewRepresentable {
    weak var controller: ChatFloatWindowController?
    let isBall: Bool
    var isExpanded = false

    func makeNSView(context: Context) -> DragSurfaceView {
        let view = DragSurfaceView()
        if isBall {
            view.setAccessibilityElement(true)
            view.setAccessibilityRole(.button)
        } else {
            view.addCollapseButton()
        }
        return view
    }

    func updateNSView(_ view: DragSurfaceView, context: Context) {
        view.controller = controller
        if isBall {
            let label = isExpanded ? "将 ChatGPT 窗口移回屏幕内" : "展开 ChatGPT"
            view.setAccessibilityLabel(label)
            view.toolTip = label
        }
    }
}

private final class CollapseButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class DragSurfaceView: NSView {
    weak var controller: ChatFloatWindowController?
    private var drag: WindowDrag?

    func addCollapseButton() {
        let button = CollapseButton()
        button.isBordered = false
        button.image = NSImage(systemSymbolName: "minus", accessibilityDescription: "收起悬浮窗")
        button.imagePosition = .imageOnly
        button.toolTip = "收起悬浮窗"
        button.target = self
        button.action = #selector(collapse)
        button.translatesAutoresizingMaskIntoConstraints = false
        addSubview(button)
        NSLayoutConstraint.activate([
            button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            button.centerYAnchor.constraint(equalTo: centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 32),
            button.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    @objc private func collapse() {
        controller?.collapse()
    }

    override func accessibilityPerformPress() -> Bool {
        guard let controller, window === controller.ballPanel else { return false }
        controller.expand()
        return true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        drag = WindowDrag(startPointer: window.convertPoint(toScreen: event.locationInWindow),
                          startOrigin: window.frame.origin)
    }

    override func mouseDragged(with event: NSEvent) {
        updateDrag(with: event)
    }

    private func updateDrag(with event: NSEvent) {
        guard let window else { return }
        let pointer = window.convertPoint(toScreen: event.locationInWindow)
        if let origin = drag?.origin(at: pointer) {
            controller?.moveWindow(window, to: origin, pointer: pointer)
        }
    }

    override func mouseUp(with event: NSEvent) {
        // 快速拖动时，抬起位置可能晚于最后一次 mouseDragged。
        updateDrag(with: event)
        guard let drag, let window, let controller else { return }
        self.drag = nil
        if drag.didDrag {
            controller.finishDrag(window)
        } else if window === controller.ballPanel {
            controller.expand()
        }
    }
}
