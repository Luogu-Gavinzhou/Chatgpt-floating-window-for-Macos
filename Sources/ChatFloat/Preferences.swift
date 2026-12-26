// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import ServiceManagement

enum WindowTheme: String, Codable, CaseIterable {
    case system, light, dark

    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum Placement: String, Codable, CaseIterable {
    case automatic, center, topLeft, topRight, bottomLeft, bottomRight

    var label: String {
        switch self {
        case .automatic: return "自动"
        case .center: return "屏幕中央"
        case .topLeft: return "左上角"
        case .topRight: return "右上角"
        case .bottomLeft: return "左下角"
        case .bottomRight: return "右下角"
        }
    }
}

enum AutoHide: Int, Codable, CaseIterable {
    case never = -1, immediately = 0, afterThree = 3, afterTen = 10, afterThirty = 30

    var label: String {
        switch self {
        case .never: return "不自动隐藏"
        case .immediately: return "立即隐藏"
        default: return "\(rawValue) 秒后隐藏"
        }
    }
}

struct WindowOptions: Codable, Equatable {
    var theme = WindowTheme.system
    var opacity = 100
    var cornerRadius = 0
    var shadow = true
    var ballPlacement = Placement.automatic
    var chatPlacement = Placement.automatic
    var autoHide = AutoHide.never

    var alpha: CGFloat { CGFloat(min(100, max(40, opacity))) / 100 }
    var radius: CGFloat { CGFloat(min(28, max(0, cornerRadius))) }
}

@MainActor
final class Preferences: ObservableObject {
    private let defaults: UserDefaults
    private let hotKey = GlobalShortcut()
    var onWindowChange: ((WindowOptions, WindowOptions) -> Void)?
    @Published var window: WindowOptions {
        didSet {
            guard oldValue != window else { return }
            defaults.set(try? JSONEncoder().encode(window), forKey: "windowOptions")
            onWindowChange?(oldValue, window)
        }
    }
    @Published private(set) var shortcut: Shortcut
    @Published private(set) var shortcutError: String?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        window = defaults.data(forKey: "windowOptions")
            .flatMap { try? JSONDecoder().decode(WindowOptions.self, from: $0) } ?? WindowOptions()
        let saved = defaults.data(forKey: "globalShortcut")
            .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
        shortcut = saved.flatMap { $0.isValid ? $0 : nil } ?? Shortcut()
    }

    func startShortcut(action: @escaping () -> Void) {
        hotKey.onPress = action
        if shortcut.enabled && !hotKey.apply(shortcut) {
            var disabled = shortcut
            disabled.enabled = false
            updateShortcut(disabled)
            shortcutError = "快捷键不可用，请换一个组合再启用。"
        }
    }

    func updateShortcut(_ value: Shortcut) {
        guard value != shortcut else { return }
        guard hotKey.apply(value) else {
            shortcutError = "该组合已被占用或不可用，原设置已保留。"
            return
        }
        shortcutError = nil
        shortcut = value
        defaults.set(try? JSONEncoder().encode(value), forKey: "globalShortcut")
    }
}

protocol LoginService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginService {}

@MainActor
final class LoginItem: ObservableObject {
    private let service: LoginService
    @Published private(set) var status: SMAppService.Status
    @Published private(set) var error: String?

    init(service: LoginService = SMAppService.mainApp) {
        self.service = service
        status = service.status
    }

    var registered: Bool { status == .enabled || status == .requiresApproval }

    func refresh() {
        status = service.status
    }

    func setEnabled(_ enabled: Bool) {
        error = nil
        defer { refresh() }
        do {
            if enabled {
                try service.register()
                if service.status == .notFound { error = "请在系统登录项中手动添加 ChatFloat.app。" }
            } else {
                try service.unregister()
            }
        } catch {
            self.error = "无法更改登录项。请在系统登录项中手动添加或移除 ChatFloat.app。\n\(error.localizedDescription)"
        }
    }
}
