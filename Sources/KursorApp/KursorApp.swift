import KursorCore
import SwiftUI

@main
struct KursorApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.activeProfile?.symbol ?? "keyboard")
        }
        .menuBarExtraStyle(.window)

        Window("Kursor", id: "dashboard") {
            DashboardView()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 600)
                .tint(Theme.mint)
        }
        .windowResizability(.contentMinSize)
    }
}
