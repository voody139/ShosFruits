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

/// Root shell: a custom tab bar over five studios.
struct RootView: View {
    @State private var tab: Tab = .home

    enum Tab: String, CaseIterable, Identifiable {
        case home, studio, files, system, settings
        var id: String { rawValue }

        var title: String {
            switch self {
            case .home: "Home"
            case .studio: "Studio"
            case .files: "Files"
            case .system: "System"
            case .settings: "Settings"
            }
        }

        var symbol: String {
            switch self {
            case .home: "square.grid.2x2"
            case .studio: "paintpalette"
            case .files: "folder"
            case .system: "waveform.path.ecg"
            case .settings: "slider.horizontal.3"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            // Every tab owns its own navigation stack: the tab bar stays put while
            // a tab pushes deeper screens, which is the behaviour people expect.
            Group {
                switch tab {
                case .home: NavigationStack { HomeView() }
                case .studio: NavigationStack { StudioView() }
                case .files: NavigationStack { FileWorkshopView() }
                case .system: NavigationStack { SystemView() }
                case .settings: NavigationStack { SettingsView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBar(selection: $tab)
        }
    }
}

private struct TabBar: View {
    @Binding var selection: RootView.Tab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(RootView.Tab.allCases) { item in
                let active = item == selection
                Button {
                    withAnimation(.snappy(duration: 0.22)) { selection = item }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 17, weight: active ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(active ? Theme.accent : Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Theme.accent.opacity(0.14))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }
}
