import SwiftUI

/// The Studio tab: one entry point for every appearance tool.
struct StudioView: View {
    @Environment(AppModel.self) private var app

    /// A tool entry. A struct rather than a tuple, because `ForEach` needs a real
    /// `id` and Swift has no key path into tuple elements.
    private struct Tool: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let symbol: String
        let destination: AnyView
        let privilege: Privilege
    }

    private var tools: [Tool] {
        [
            Tool(id: "wallpapers",
                 title: "Wallpaper Studio",
                 subtitle: "Procedural wallpapers at exact panel resolution",
                 symbol: "photo.on.rectangle.angled",
                 destination: AnyView(WallpaperStudioView()),
                 privilege: .publicAPI),
            Tool(id: "icons",
                 title: "Icon Studio",
                 subtitle: "Compose an icon grid and export a PNG sheet",
                 symbol: "square.grid.3x3.fill",
                 destination: AnyView(IconStudioView()),
                 privilege: .publicAPI),
            Tool(id: "fonts",
                 title: "Font Lab",
                 subtitle: "Browse, preview and register fonts for this app",
                 symbol: "textformat",
                 destination: AnyView(FontLabView()),
                 privilege: .publicAPI),
            Tool(id: "widgets",
                 title: "Widget Composer",
                 subtitle: "Configure the home and lock screen widget",
                 symbol: "rectangle.3.group",
                 destination: AnyView(WidgetComposerView()),
                 privilege: .publicAPI)
        ]
    }

    var body: some View {
        StudioScreen(title: "Studio",
                     subtitle: "Everything that makes the phone look like yours") {
            ForEach(tools) { tool in
                NavigationLink { tool.destination } label: {
                    Card(padding: Theme.space3) {
                        HStack(spacing: Theme.space3) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 18))
                                .frame(width: 40, height: 40)
                                .background(Theme.accent.opacity(0.12),
                                            in: RoundedRectangle(cornerRadius: 11))
                                .foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tool.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(tool.subtitle)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.textTertiary)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            if !app.library.items.isEmpty {
                recentWork
            }

            lockedFeatures

            Disclaimer(text: "Rendering and exporting are fully supported. Applying these to the "
                       + "system shell is not: iOS reserves that for Apple.")
        }
    }

    private var recentWork: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Recent work", subtitle: "\(app.library.items.count) items")
            ScrollView(.horizontal) {
                HStack(spacing: Theme.space2) {
                    ForEach(app.library.items.prefix(8)) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Image(systemName: item.kind.symbol)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.cyan)
                            Text(item.name)
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(2)
                            Text(item.sizeLabel)
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .frame(width: 116, height: 92, alignment: .topLeading)
                        .padding(Theme.space2)
                        .background(Theme.panel,
                                    in: RoundedRectangle(cornerRadius: Theme.innerRadius,
                                                         style: .continuous))
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var lockedFeatures: some View {
        Card {
            SectionHeader(title: "Needs privileged access",
                          subtitle: "listed for honesty, not implemented")
            ForEach(Capabilities.all.filter { $0.privilege == .privileged }) { entry in
                HStack(alignment: .top, spacing: Theme.space2) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.danger)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                        Text(entry.note)
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
