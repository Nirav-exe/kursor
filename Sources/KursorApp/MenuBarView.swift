import AppKit
import KursorCore
import SwiftUI

/// The small panel that drops down from the menu bar icon, in the same sticker style and theme
/// as the dashboard.
struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconTile(symbol: "cursorarrow.rays", size: 30, glyph: 14)
                Text(AppVariant.name).font(.system(size: 19, weight: .black, design: .rounded))
                Spacer()
                ThemeButton(key: ThemeChoice.menuBarKey, size: 28)
            }

            VStack(alignment: .leading, spacing: 8) {
                HUDLabel("Profile", prominent: false)
                ForEach(model.profiles) { profile in
                    let active = profile.id == model.activeProfileID
                    Button {
                        model.activate(profile)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: profile.symbol)
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 20)
                            Text(profile.name)
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                            Spacer()
                            if active { Image(systemName: "checkmark").font(.system(size: 12, weight: .black)) }
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                    }
                    .buttonStyle(KeycapButtonStyle(selected: active, radius: 12, depth: 4))
                    .padding(.bottom, 4)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }

            Toggle("Auto-switch by app", isOn: $model.autoSwitchEnabled)
                .toggleStyle(.switch)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .help("Switch profiles when an app listed in a profile comes to the front")

            VStack(alignment: .leading, spacing: 9) {
                ForEach(model.devices) { device in
                    HStack(spacing: 9) {
                        StatusLight(on: device.connected)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(device.name).font(.system(size: 13, weight: .black, design: .rounded))
                            Text(device.detail).font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if let message = model.lastMessage {
                    Text(message).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(3)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            HStack(spacing: 10) {
                Button("Open Dashboard") {
                    openWindow(id: "dashboard")
                    NSApp.activate()
                }
                .glassButton(prominent: true)
                Spacer()
                CoffeeButton()
                QuitButton(inMenuBar: true)
            }
        }
        .padding(16)
        .padding(.bottom, 4)
        .frame(width: 300)
        .foregroundStyle(Theme.ink, Theme.inkSecondary)
        .fontDesign(.rounded)
        .background(GlassBackdrop())
        .tint(Theme.accent)
        .menuBarTheme()
    }
}
