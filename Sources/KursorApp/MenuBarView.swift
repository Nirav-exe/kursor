import AppKit
import KursorCore
import SwiftUI

/// The small panel that drops down from the menu bar icon.
struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Kursor").font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Profile").font(.caption).foregroundStyle(.secondary)
                ForEach(model.profiles) { profile in
                    Button {
                        model.activate(profile)
                    } label: {
                        HStack {
                            Image(systemName: profile.symbol).frame(width: 20)
                            Text(profile.name)
                            Spacer()
                            if profile.id == model.activeProfileID {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 3)
                }
            }

            Divider()

            ForEach(model.devices) { device in
                HStack {
                    Circle()
                        .fill(device.connected ? Color.green : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading) {
                        Text(device.name)
                        Text(device.detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            if let message = model.lastMessage {
                Text(message).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }

            Divider()

            HStack {
                Button("Open Dashboard") {
                    openWindow(id: "dashboard")
                    NSApp.activate()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 280)
    }
}
