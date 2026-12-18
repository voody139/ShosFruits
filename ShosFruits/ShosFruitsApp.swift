import SwiftUI

@main
struct ShosFruitsApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(model.settings.appearance.colorScheme)
                .tint(model.settings.accent.color)
        }
    }
}

/// Root shell.
///
/// TabView, not a hand-rolled bar: the system bar handles selection state,
/// accessibility, the iPad layout and the safe area for free, and it is the one
/// control every iPhone user already knows how to use.
struct RootView: View {
    @State private var selection = Tab.home

    enum Tab: Hashable {
        case home, studio, files, system, settings
    }

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { HomeView() }
                .tabItem { Label("Home", systemImage: "house") }
                .tag(Tab.home)

            NavigationStack { StudioView() }
                .tabItem { Label("Studio", systemImage: "paintpalette") }
                .tag(Tab.studio)

            NavigationStack { FileWorkshopView() }
                .tabItem { Label("Files", systemImage: "folder") }
                .tag(Tab.files)

            NavigationStack { SystemView() }
                .tabItem { Label("System", systemImage: "waveform.path.ecg") }
                .tag(Tab.system)

            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
    }
}
