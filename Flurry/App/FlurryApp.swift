import SwiftUI

@main
struct FlurryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environment(model)
                .preferredColorScheme(.dark)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: model.menuSymbol)
                if !model.menuTitle.isEmpty {
                    Text(model.menuTitle).monospacedDigit()
                }
            }
            .accessibilityLabel(Text(model.weather?.condition.title ?? "Flurry"))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !AppModel.isRunningTests { MoveToApplications.offerIfNeeded() }
    }
}
