import AppKit
import KursorCore
import SwiftUI

extension Notification.Name {
    /// Posted when Kursor is opened again while it is already running.
    static let showDashboard = Notification.Name("kursor.showDashboard")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Set by the app so Cmd-Q, the power button and logging out all run the same cleanup.
    @MainActor var onTerminate: (() -> Void)?

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { onTerminate?() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NotificationCenter.default.post(name: .showDashboard, object: nil)
        return true
    }
}

@main
struct KursorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(model)
        } label: {
            // The icon is created at launch and lives for the whole run, so hook quitting here.
            MenuBarIcon()
                .onAppear { appDelegate.onTerminate = { [model] in model.shutdown() } }
        }
        .menuBarExtraStyle(.window)

        Window(AppVariant.name, id: "dashboard") {
            DashboardView()
                .environmentObject(model)
                // No .frame(minWidth:) here: a minimum on the whole split view stopped the page from
                // shrinking while the sidebar opened, so it overflowed and snapped. The columns carry
                // their own minimums instead (sidebar 200, detail 560).
                .tint(Theme.accent)
        }
        .windowResizability(.contentMinSize)
    }
}

/// The menu bar icon. It lives for the whole run, so it also opens the dashboard at launch
/// and whenever Kursor is opened again (the icon can hide behind a MacBook's notch).
private struct MenuBarIcon: View {
    @Environment(\.openWindow) private var openWindow
    private static let logo = MenuBarLogo.image()

    var body: some View {
        Image(nsImage: Self.logo)
            .renderingMode(.template)
            .onAppear(perform: showDashboard)
            .onReceive(NotificationCenter.default.publisher(for: .showDashboard)) { _ in showDashboard() }
    }

    private func showDashboard() {
        openWindow(id: "dashboard")
        NSApp.activate()
    }
}
