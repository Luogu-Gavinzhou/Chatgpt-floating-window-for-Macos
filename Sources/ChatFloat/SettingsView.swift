// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import ServiceManagement
import SwiftUI

@MainActor
struct SettingsView: View {
    @ObservedObject var preferences: Preferences
    @StateObject private var login = LoginItem()
    let close: () -> Void

    private func shortcutBinding<T>(_ field: WritableKeyPath<Shortcut, T>) -> Binding<T> {
        Binding(get: { preferences.shortcut[keyPath: field] }, set: { value in
            var next = preferences.shortcut
            next[keyPath: field] = value
            preferences.updateShortcut(next)
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("通用") {
                    Toggle("登录 Mac 时启动 ChatFloat",
                           isOn: Binding(get: { login.registered }, set: login.setEnabled))
                    if login.status == .requiresApproval || login.error != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(login.error ?? "请在系统设置中允许 ChatFloat 登录时打开。")
                                .font(.caption)
                            Button("打开系统登录项") { SMAppService.openSystemSettingsLoginItems() }
                        }
                    }
                    Picker("切换到其他应用后", selection: $preferences.window.autoHide) {
                        ForEach(AutoHide.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Toggle("用全局快捷键显示或收起聊天窗口", isOn: shortcutBinding(\.enabled))
                    LabeledContent("组合键") {
                        HStack(spacing: 6) {
                            Picker("修饰键", selection: shortcutBinding(\.flags)) {
                                ForEach(Shortcut.modifiers, id: \.flags) { Text($0.title).tag($0.flags) }
                            }
                            .frame(width: 92)
                            Text("+").foregroundStyle(.secondary)
                            Picker("主键", selection: shortcutBinding(\.code)) {
                                ForEach(Shortcut.keys, id: \.code) { Text($0.title).tag($0.code) }
                            }
                            .frame(width: 78)
                        }
                        .labelsHidden()
                    }
                    if let message = preferences.shortcutError {
                        Text(message).font(.caption).foregroundStyle(.red)
                    }
                }
                Section("默认位置") {
                    placement("启动时的悬浮球", automatic: "上次位置", selection: $preferences.window.ballPlacement)
                    placement("展开时的聊天窗口", automatic: "悬浮球旁", selection: $preferences.window.chatPlacement)
                }
                Section("外观") {
                    Picker("主题", selection: $preferences.window.theme) {
                        Text("跟随系统").tag(WindowTheme.system)
                        Text("浅色").tag(WindowTheme.light)
                        Text("深色").tag(WindowTheme.dark)
                    }
                    .pickerStyle(.segmented)
                    slider("窗口不透明度", value: $preferences.window.opacity, range: 40...100, unit: "%")
                    slider("窗口圆角", value: $preferences.window.cornerRadius, range: 0...28, unit: " pt")
                    Toggle("窗口阴影", isOn: $preferences.window.shadow)
                }
            }
            .formStyle(.grouped)
            .toggleStyle(.switch)
            Divider()
            HStack {
                Button("还原窗口设置") { preferences.window = WindowOptions() }
                Spacer()
                Button("完成", action: close).keyboardShortcut(.defaultAction)
            }
            .padding(14)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }

    private func placement(_ title: String, automatic: String, selection: Binding<Placement>) -> some View {
        Picker(title, selection: selection) {
            ForEach(Placement.allCases, id: \.self) { item in
                Text(item == .automatic ? automatic : item.label).tag(item)
            }
        }
    }

    private func slider(_ label: String, value: Binding<Int>, range: ClosedRange<Double>, unit: String) -> some View {
        LabeledContent(label) {
            Slider(value: Binding(get: { Double(value.wrappedValue) }, set: { newValue in
                let rounded = Int(newValue.rounded())
                if rounded != value.wrappedValue { value.wrappedValue = rounded }
            }), in: range)
                .frame(width: 164)
                .accessibilityLabel(label)
            Text("\(value.wrappedValue)\(unit)").monospacedDigit().frame(width: 54, alignment: .trailing)
        }
    }
}
