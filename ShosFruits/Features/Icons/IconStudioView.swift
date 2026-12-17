import SwiftUI

/// Icon Studio: live grid, style switches, per-cell editing and PNG export.
struct IconStudioView: View {
    @State private var design = IconSheetDesign()
    @State private var pixelWidth: Double = 1170
    @State private var export: ImageExporter.Export?
    @State private var error: String?
    @State private var editingCell: IconCell?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space4) {
                Card(padding: 0) {
                    IconSheetView(design: design, pixelWidth: 360)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius,
                                                    style: .continuous))
                }

                styles
                layout
                cellEditor
                exportSection

                Disclaimer(text: "A third-party app cannot replace SpringBoard icons. "
                           + "What it can do is design and export the sheet — you apply it to a "
                           + "launcher, a mockup or a project of your own.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle("Icon Studio")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $export) { item in
            ExportSheet(title: "Icon sheet", data: item.data,
                        baseName: "shos-icons-\(design.style.rawValue)")
        }
        .sheet(item: $editingCell) { cell in
            CellEditorSheet(cell: cell) { updated in
                if let index = design.cells.firstIndex(where: { $0.id == cell.id }) {
                    design.cells[index] = updated
                }
            }
        }
        .alert("Export failed", isPresented: .init(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private var styles: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Style")
            HStack(spacing: Theme.space2) {
                ForEach(IconStyle.allCases) { item in
                    let active = design.style == item
                    Button { design.style = item } label: {
                        Text(item.title)
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(active ? Theme.accent : Theme.textSecondary)
                            .background(active ? Theme.accent.opacity(0.14) : Theme.panel,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var layout: some View {
        Card {
            SectionHeader(title: "Layout")
            HStack {
                Text("Columns").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Spacer()
                Stepper("\(design.columns)", value: $design.columns, in: 2...6)
                    .labelsHidden()
                    .tint(Theme.accent)
                Text("\(design.columns)").font(Theme.mono(12)).frame(width: 20)
            }
            HStack {
                Text("Corner radius").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Slider(value: $design.cornerRadius, in: 0...40).tint(Theme.accent)
                Text("\(Int(design.cornerRadius))").font(Theme.mono(12)).frame(width: 26)
            }
            HStack {
                Text("Spacing").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Slider(value: $design.spacing, in: 4...32).tint(Theme.accent)
                Text("\(Int(design.spacing))").font(Theme.mono(12)).frame(width: 26)
            }
            Toggle("Show labels", isOn: $design.showLabels)
                .font(.system(size: 12))
                .tint(Theme.accent)
        }
    }

    private var cellEditor: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Cells", subtitle: "tap to change icon, label or tint")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.space2),
                                     count: 6), spacing: Theme.space2) {
                ForEach(design.cells) { cell in
                    Button { editingCell = cell } label: {
                        IconTileView(cell: cell, style: design.style,
                                     cornerRadius: 12, side: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Export")
            HStack {
                Text("Width").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Slider(value: $pixelWidth, in: 640...2048, step: 10).tint(Theme.cyan)
                Text("\(Int(pixelWidth))px").font(Theme.mono(11)).frame(width: 58)
            }
            Button("Render and export…") { render() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    @MainActor
    private func render() {
        let design = self.design
        let width = CGFloat(pixelWidth)
        // Height = padding + rows of tiles (+ label strip) + row spacing.
        let tileSide = (width - CGFloat(design.spacing) * CGFloat(design.columns + 1))
            / CGFloat(design.columns)
        let rows = (Double(design.cells.count) / Double(design.columns)).rounded(.up)
        let labelHeight = design.showLabels ? tileSide * 0.3 : 0
        let height = CGFloat(design.spacing) * (CGFloat(rows) + 1)
            + CGFloat(rows) * (tileSide + labelHeight)

        do {
            let data = try ImageExporter.png(
                IconSheetView(design: design, pixelWidth: width)
                    .frame(width: width, height: height),
                pixelSize: CGSize(width: width, height: height)
            )
            export = ImageExporter.Export(
                data: data,
                fileName: "shos-icons-\(design.style.rawValue).png",
                pixelSize: CGSize(width: width, height: height)
            )
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Small sheet for editing a single cell.
private struct CellEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: IconCell
    let onSave: (IconCell) -> Void

    private let tints: [UInt32] = [
        0xB6F09C, 0x7FD1E8, 0xC0A6F5, 0xFFC46B, 0xFF7A6B, 0xEF5350,
        0x66BB6A, 0xE3E8ED, 0x9FB4C7
    ]

    init(cell: IconCell, onSave: @escaping (IconCell) -> Void) {
        _draft = State(initialValue: cell)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.space4) {
                    HStack {
                        Spacer()
                        IconTileView(cell: draft, style: .glass, cornerRadius: 20, side: 84)
                        Spacer()
                    }

                    SectionHeader(title: "Label")
                    TextField("Label", text: $draft.label)
                        .textFieldStyle(.plain)
                        .padding(Theme.space3)
                        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))

                    SectionHeader(title: "Tint")
                    HStack(spacing: Theme.space2) {
                        ForEach(tints, id: \.self) { hex in
                            Button { draft.tintHex = hex } label: {
                                Circle().fill(Color(hex: hex))
                                    .frame(height: 28)
                                    .overlay(Circle().strokeBorder(
                                        draft.tintHex == hex ? .white : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    SectionHeader(title: "Symbol", subtitle: draft.symbol)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(40), spacing: 8),
                                             count: 6), spacing: 8) {
                        ForEach(IconSheetDesign.symbolChoices, id: \.self) { symbol in
                            Button { draft.symbol = symbol } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 16))
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(draft.symbol == symbol
                                                     ? Theme.accent : Theme.textSecondary)
                                    .background(Theme.panel,
                                                in: RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(Theme.space4)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Edit cell")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(draft); dismiss() }
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
