import AppKit
import SwiftUI

@main enum Main {
    @MainActor static func main() {
        if let i = CommandLine.arguments.firstIndex(of: "--snapshots"), i + 1 < CommandLine.arguments.count {
            Snapshots.render(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
        } else {
            KulaktanApp.main()
        }
    }
}

struct KulaktanApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra { MenuView(model: model) } label: { MenuLabel(model: model) }
            .menuBarExtraStyle(.window)
        Window("Kulaktan", id: "onboarding") { OnboardingView(model: model) }
            .windowResizability(.contentSize)
            .defaultLaunchBehavior(.suppressed)
        Settings { SettingsView(model: model) }
    }
}

/// Menü simgesi açılışta her zaman görünür; ilk kurulum penceresi buradan açılır.
private struct MenuLabel: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        MenuIcon(status: model.status)
            .accessibilityLabel("Kulaktan")
            .task {
                guard !model.onboarded else { return }
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "onboarding")
            }
    }
}
