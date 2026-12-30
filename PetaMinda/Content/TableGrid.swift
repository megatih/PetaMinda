import MindaCore
import MindaRender
import SwiftUI

struct TableGrid: View {
    let grid: TableSession
    let focus: () -> Void
    var body: some View {
        let sheet = grid.sheet
        let values = grid.values
        ScrollViewReader { scroll in
            ScrollView([.horizontal, .vertical]) {
                LazyVStack(alignment: .leading, spacing: 1, pinnedViews: [.sectionHeaders]) {
                    Section {
                        ForEach(values.indices, id: \.self) { row in
                            HStack(spacing: 1) {
                                heading(String(row + 1), width: 44)
                                ForEach(values[row].indices, id: \.self) { column in
                                    let spot = CellAddress(row, column)
                                    let label = spot.name
                                    let text = values[row][column]
                                    let style = sheet.styles[label] ?? CellAppearance()
                                    let head = row == 0 && sheet.header
                                    let paper =
                                        head
                                        ? sheet.accent
                                        : sheet.banded && row.isMultiple(of: 2) ? "#F1F6F7" : "#FFFFFF"
                                    let align = style.alignment ?? (Double(text) == nil ? "left" : "right")
                                    Button {
                                        grid.select(spot)
                                        focus()
                                    } label: {
                                        Text(text).lineLimit(1).fontWeight(head || style.bold ? .bold : .regular)
                                            .italic(style.italic).underline(style.underline)
                                            .foregroundStyle(
                                                Color(
                                                    cgColor: .mapColor(
                                                        style.text ?? (head ? "#FFFFFF" : "#20314A")))
                                            )
                                            .padding(.horizontal, 7)
                                            .frame(
                                                width: 121, height: 31,
                                                alignment: align == "right"
                                                    ? .trailing : align == "center" ? .center : .leading
                                            )
                                            .background(Color(cgColor: .mapColor(style.fill ?? paper)))
                                            .contentShape(.rect)
                                            .overlay {
                                                if spot == grid.selected {
                                                    Rectangle().strokeBorder(.white.opacity(0.8), lineWidth: 4)
                                                    Rectangle().strokeBorder(.tint, lineWidth: 2)
                                                }
                                            }
                                    }
                                    .id(spot)
                                    .buttonStyle(.plain)
                                    .help(text)
                                    .accessibilityLabel(label)
                                    .accessibilityValue(text)
                                    .accessibilityIdentifier("cell-" + label)
                                    .accessibilityAddTraits(spot == grid.selected ? .isSelected : [])
                                }
                            }
                        }
                    } header: {
                        HStack(spacing: 1) {
                            heading("", width: 44)
                            ForEach(0..<sheet.columns, id: \.self) { col in
                                heading(CellAddress.columnName(col), width: 121)
                            }
                        }
                    }
                }.background(Color(cgColor: .mapColor("#C8D3DC")))
            }
            .onChange(of: grid.selected) { _, address in scroll.scrollTo(address) }
            .background(.background, in: .rect(cornerRadius: 9))
            .clipShape(.rect(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.separator, lineWidth: 0.5))
        }
    }
    private func heading(_ label: String, width: CGFloat) -> some View {
        Text(label).font(.caption.monospacedDigit().weight(.medium))
            .foregroundStyle(Color(cgColor: .mapColor("#374E62")))
            .frame(width: width, height: 31)
            .background(Color(cgColor: .mapColor("#DEE7ED")))
    }
}
