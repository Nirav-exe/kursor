import AppKit
import KursorCore
import SwiftUI

/// The small panel that drops down from the menu bar icon.
struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        GlassGroup(spacing: 10) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Kursor").font(.system(.headline, design: .rounded))

                VStack(alignment: .leading, spacing: 6) {
                    Text("PROFILE").font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
                    ForEach(model.profiles) { profile in
                        let active = profile.id == model.activeProfileID
                        Button {
                            model.activate(profile)
                        } label: {
                            HStack {
                                Image(systemName: profile.symbol).frame(width: 20)
                                Text(profile.name)
                                Spacer()
                                if active { Image(systemName: "checkmark") }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                            .contentShape(Capsule())
                        }
                        // A real button style, not glass painted on a plain button's label:
                        // interactive glass inside the label swallowed the clicks.
                        .glassButton(prominent: active)
                        .buttonBorderShape(.capsule)
                        .controlSize(.large)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }

                Toggle("Auto-switch by app", isOn: $model.autoSwitchEnabled)
                    .toggleStyle(.switch)
                    .help("Switch profiles when an app listed in a profile comes to the front")

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(model.devices) { device in
                        HStack {
                            Circle()
                                .fill(device.connected ? Color.green : Color.secondary.opacity(0.4))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading) {
                                Text(device.name)
                                Text(device.detail).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if let message = model.lastMessage {
                        Text(message).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                HStack {
                    Button("Open Dashboard") {
                        openWindow(id: "dashboard")
                        NSApp.activate()
                    }
                    .glassButton(prominent: true)
                    Spacer()
                    Button("Quit") { NSApp.terminate(nil) }
                        .glassButton()
                }
                .buttonBorderShape(.capsule)
            }
        }
        .padding(14)
        .frame(width: 290)
        .tint(Theme.mint)
    }
}
