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
                .frame(minWidth: 820, minHeight: 540)
        }
        .windowResizability(.contentMinSize)
    }
}
