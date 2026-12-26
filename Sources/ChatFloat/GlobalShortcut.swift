// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import Carbon.HIToolbox
import Foundation

struct Shortcut: Codable, Equatable {
    static let modifiers: [(title: String, flags: Int)] = [
        ("⌃⌥", controlKey | optionKey), ("⌘⌥", cmdKey | optionKey),
        ("⌘⇧", cmdKey | shiftKey), ("⌃⇧", controlKey | shiftKey),
        ("⌃⌘", controlKey | cmdKey), ("⌥⇧", optionKey | shiftKey),
        ("⌃⌥⌘", controlKey | optionKey | cmdKey)
    ]
    static let keys: [(title: String, code: Int)] = [
        ("空格", kVK_Space),
        ("A", kVK_ANSI_A), ("B", kVK_ANSI_B), ("C", kVK_ANSI_C), ("D", kVK_ANSI_D),
        ("E", kVK_ANSI_E), ("F", kVK_ANSI_F), ("G", kVK_ANSI_G), ("H", kVK_ANSI_H),
        ("I", kVK_ANSI_I), ("J", kVK_ANSI_J), ("K", kVK_ANSI_K), ("L", kVK_ANSI_L),
        ("M", kVK_ANSI_M), ("N", kVK_ANSI_N), ("O", kVK_ANSI_O), ("P", kVK_ANSI_P),
        ("Q", kVK_ANSI_Q), ("R", kVK_ANSI_R), ("S", kVK_ANSI_S), ("T", kVK_ANSI_T),
        ("U", kVK_ANSI_U), ("V", kVK_ANSI_V), ("W", kVK_ANSI_W), ("X", kVK_ANSI_X),
        ("Y", kVK_ANSI_Y), ("Z", kVK_ANSI_Z),
        ("0", kVK_ANSI_0), ("1", kVK_ANSI_1), ("2", kVK_ANSI_2), ("3", kVK_ANSI_3),
        ("4", kVK_ANSI_4), ("5", kVK_ANSI_5), ("6", kVK_ANSI_6), ("7", kVK_ANSI_7),
        ("8", kVK_ANSI_8), ("9", kVK_ANSI_9)
    ]

    var enabled = false
    var flags = controlKey | optionKey
    var code = kVK_Space

    var isValid: Bool {
        Self.modifiers.contains { $0.flags == flags } && Self.keys.contains { $0.code == code }
    }
}

// 只注册用户选定的组合，不监听其他按键。
final class GlobalShortcut {
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?
    private var currentID = EventHotKeyID(signature: 0x43464C54, id: 0)
    var onPress: (() -> Void)?

    func apply(_ shortcut: Shortcut) -> Bool {
        guard shortcut.isValid else { return false }
        guard shortcut.enabled else {
            if let registration { UnregisterEventHotKey(registration) }
            registration = nil
            return true
        }
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                let owner = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
                var key = EventHotKeyID()
                let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                               EventParamType(typeEventHotKeyID), nil,
                                               MemoryLayout<EventHotKeyID>.size, nil, &key)
                guard result == noErr, owner.registration != nil,
                      key.signature == owner.currentID.signature, key.id == owner.currentID.id
                else { return OSStatus(eventNotHandledErr) }
                owner.onPress?()
                return noErr
            }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
            guard status == noErr else { return false }
        }

        // 新组合注册成功之后才释放旧组合，冲突时原快捷键仍可用。
        var next: EventHotKeyRef?
        let nextID = EventHotKeyID(signature: currentID.signature, id: currentID.id &+ 1)
        let status = RegisterEventHotKey(UInt32(shortcut.code), UInt32(shortcut.flags), nextID,
                                         GetApplicationEventTarget(), 0, &next)
        guard status == noErr, let next else { return false }
        if let registration { UnregisterEventHotKey(registration) }
        registration = next
        currentID = nextID
        return true
    }

    deinit {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
    }
}
