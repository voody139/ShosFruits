import SwiftUI

/// Icon Studio: a live sheet preview at the top, native controls underneath.
struct IconStudioView: View {
    @State private var design = IconSheetDesign()
    @State private var pixelWidth: Double = 1170
    @State private var export: ImageExporter.Export?
    @State private var error: String?
    @State private var editingCell: IconCell?

    var body: some View {
        List {
            Section {
                preview
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Style") {
                Picker("Style", selection: $design.style) {
                    ForEach(IconStyle.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Layout") {
                Stepper(value: $design.columns, in: 2...6) {
                    HStack {
                        Text("Columns").foregroundStyle(.secondary)
                        Spacer()
                        Text("\(design.columns)").font(.body.monospacedDigit())
                    }
                }
                slider("Corner radius", value: $design.cornerRadius, range: 0...40)
                slider("Spacing", value: $design.spacing, range: 4...32)
                Toggle("Show labels", isOn: $design.showLabels)
            }

            Section {
                cellGrid
            } header: {
                Text("Cells")
            } footer: {
                Text("Tap a tile to change its symbol, label or tint.")
            }

            Section("Export") {
                slider("Width", value: $pixelWidth, range: 640...2048, integer: true)
                Button {
                    render()
                } label: {
                    Text("Render and export…").fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
            }

            Section {
                Disclaimer(
                    text: "A third-party app cannot replace SpringBoard icons. What it can do is design and export the sheet."
                )
                .listRowBackground(Color.clear)
            }
        }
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
            get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private var preview: some View {
        ScrollView(.horizontal) {
            IconSheetView(design: design, pixelWidth: 340)
                .frame(width: 340)
        }
        .padding(.vertical, 8)
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity)
    }

    private func slider(_ title: String, value: Binding<Double>,
                        range: ClosedRange<Double>, integer: Bool = false) -> some View {
        let shown = integer
            ? "\(Int(value.wrappedValue))"
            : String(format: "%.0f", value.wrappedValue)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text(shown)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            Slider(value: value, in: range)
        }
        .padding(.vertical, 2)
    }

    /// Split out of `body`: the compiler needs the type-checker's budget for the
    /// rest of the screen, and this grid is self-contained.
    private var cellGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8),
                                 count: 6), spacing: 8) {
            ForEach(design.cells) { cell in
                Button { editingCell = cell } label: {
                    IconTileView(cell: cell, style: design.style,
                                 cornerRadius: 10, side: 42)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    @MainActor
    private func render() {
        let design = self.design
        let width = CGFloat(pixelWidth)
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

/// Sheet for editing a single cell.
private struct CellEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: IconCell
    let onSave: (IconCell) -> Void

    private let tints: [Color] = [.red, .orange, .yellow, .green, .mint,
                                  .teal, .cyan, .blue, .indigo, .purple,
                                  .pink, .brown]

    init(cell: IconCell, onSave: @escaping (IconCell) -> Void) {
        _draft = State(initialValue: cell)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            List {
                previewSection
                labelSection
                tintSection
                symbolSection
            }
            .navigationTitle("Edit cell")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(draft); dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var previewSection: some View {
        Section {
            HStack {
                Spacer()
                IconTileView(cell: draft, style: .glass, cornerRadius: 18, side: 76)
                Spacer()
            }
            .listRowBackground(Color.clear)
        }
    }

    private var labelSection: some View {
        Section("Label") {
            TextField("Label", text: $draft.label)
        }
    }

    private var tintSection: some View {
        Section("Tint") {
            tintGrid
        }
    }

    private var tintGrid: some View {
        LazyVGrid(columns: tintColumns, spacing: 10) {
            ForEach(tints, id: \.self) { tint in
                Button { draft.tintHex = tint.resolvedHex } label: {
                    tintSwatch(tint)
                }
                .buttonStyle(.plain)
            }
        }
        .listRowBackground(Color.clear)
    }

    /// Split out so the ternary has an unambiguous type context.
    private func tintSwatch(_ tint: Color) -> some View {
        let isSelected = draft.tint == tint
        let ring: Color = isSelected ? .primary : .clear
        return Circle()
            .fill(tint)
            .frame(height: 30)
            .overlay(Circle().strokeBorder(ring, lineWidth: 2))
    }

    private var tintColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: 6)
    }

    private var symbolSection: some View {
        Section("Symbol") {
            symbolGrid
        }
    }

    private var symbolGrid: some View {
        LazyVGrid(columns: symbolColumns, spacing: 8) {
            ForEach(IconSheetDesign.symbolChoices, id: \.self) { symbol in
                Button { draft.symbol = symbol } label: {
                    symbolButton(symbol)
                }
                .buttonStyle(.plain)
            }
        }
        .listRowBackground(Color.clear)
    }

    private var symbolColumns: [GridItem] {
        Array(repeating: GridItem(.fixed(44), spacing: 8), count: 5)
    }

    private func symbolButton(_ symbol: String) -> some View {
        let selected = draft.symbol == symbol
        return Image(systemName: symbol)
            .font(.system(size: 17))
            .frame(width: 44, height: 40)
            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            .background(Color.primary.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 9))
    }
}

private extension Color {
    /// Stable hex for `IconCell`, which stores its tint as UInt32.
    var resolvedHex: UInt32 {
        UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            .rgbaHex
    }
}

private extension UIColor {
    var rgbaHex: UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func channel(_ v: CGFloat) -> UInt32 {
            let clamped = CGFloat(min(max(v, 0), 1)) * 255
            return UInt32(clamped)
        }
        return (channel(r) << 16) | (channel(g) << 8) | channel(b)
    }
}
