import SwiftUI

/// The Studio tab: a plain List of tools, like Settings.app. Each row has an
/// icon tile on the left and the system chevron on the right.
struct StudioView: View {
    @Environment(AppModel.self) private var app

    private struct Tool: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let symbol: String
        let tint: Color
        let destination: AnyView
    }

    private var tools: [Tool] {
        [
            Tool(id: "wallpapers", title: "Wallpaper Studio",
                 subtitle: "Procedural wallpapers at exact panel resolution",
                 symbol: "photo.on.rectangle.angled",
                 tint: Theme.cyan, destination: AnyView(WallpaperStudioView())),
            Tool(id: "icons", title: "Icon Studio",
                 subtitle: "Compose an icon grid and export a PNG sheet",
                 symbol: "square.grid.3x3.fill",
                 tint: Theme.success, destination: AnyView(IconStudioView())),
            Tool(id: "fonts", title: "Font Lab",
                 subtitle: "Browse, preview and register fonts for this app",
                 symbol: "textformat",
                 tint: .orange, destination: AnyView(FontLabView())),
            Tool(id: "widgets", title: "Widget Composer",
                 subtitle: "Configure the home and lock screen widget",
                 symbol: "rectangle.3.group",
                 tint: Theme.danger, destination: AnyView(WidgetComposerView()))
        ]
    }

    var body: some View {
        List {
            Section {
                ForEach(tools) { tool in
                    NavigationLink { tool.destination } label: {
                        HStack(spacing: 12) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(tool.tint,
                                            in: RoundedRectangle(cornerRadius: 7,
                                                                 style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tool.title)
                                Text(tool.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            } header: {
                Text("Tools")
            } footer: {
                Text("Rendering and exporting are fully supported. Applying these to the system shell is not: iOS reserves that for Apple.")
            }

            if !app.library.items.isEmpty {
                Section("Recent work") {
                    ForEach(app.library.items.prefix(6)) { item in
                        HStack(spacing: 12) {
                            Image(systemName: item.kind.symbol)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name)
                                    .font(.body)
                                    .lineLimit(1)
                                Text(item.sizeLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                ForEach(Capabilities.all.filter { $0.privilege == .privileged }) { entry in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.danger)
                            .frame(width: 20, alignment: .top)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .font(.subheadline)
                            Text(entry.note)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } header: {
                Text("Needs privileged access")
            } footer: {
                Text("Listed for honesty. None of these are implemented, and no button pretends otherwise.")
            }
        }
        .navigationTitle("Studio")
    }
}
