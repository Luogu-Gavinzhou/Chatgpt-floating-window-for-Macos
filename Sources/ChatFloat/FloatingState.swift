// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import Foundation
import Combine

@MainActor
final class FloatingState: ObservableObject {
    @Published var isExpanded = false
    let preferences: Preferences
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        preferences = Preferences(defaults: defaults)
    }

    // 沿用原有键名。负坐标可能来自主屏左侧或下方的显示器。
    private func number(_ key: String, fallback: CGFloat) -> CGFloat {
        guard let value = defaults.object(forKey: key) as? NSNumber,
              value.doubleValue.isFinite else { return fallback }
        return CGFloat(value.doubleValue)
    }

    var ballOrigin: CGPoint {
        get {
            CGPoint(x: number("ballX", fallback: 100), y: number("ballY", fallback: 500))
        }
        set {
            defaults.set(Double(newValue.x), forKey: "ballX")
            defaults.set(Double(newValue.y), forKey: "ballY")
        }
    }

    var expandedSize: CGSize {
        get {
            let width = number("expandedWidth", fallback: 760)
            let height = number("expandedHeight", fallback: 620)
            return CGSize(width: width > 0 ? width : 760, height: height > 0 ? height : 620)
        }
        set {
            defaults.set(Double(newValue.width), forKey: "expandedWidth")
            defaults.set(Double(newValue.height), forKey: "expandedHeight")
        }
    }
}
