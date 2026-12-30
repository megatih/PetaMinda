import CoreTransferable
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI
import UniformTypeIdentifiers

nonisolated enum Stencil: Codable, CaseIterable, Hashable, Sendable {
    case center, floating, flow(FlowSymbol)

    static let allCases: [Self] = [.center, .floating] + FlowSymbol.allCases.map(Self.flow)
    var title: String {
        switch self {
        case .center: "Central Idea"
        case .floating: "Floating Text"
        case .flow(let symbol): symbol.name
        }
    }
}

nonisolated struct StencilTransfer: Codable, Equatable, Sendable, Transferable, Identifiable {
    var id: Stencil { stencil }
    let stencil: Stencil
    let window: UUID
    let revision: Int
    static let type = UTType(exportedAs: "io.github.megatih.petaminda.stencil", conformingTo: .data)

    static func decode(_ bytes: Data) throws -> Self {
        guard bytes.count <= 512 else { throw MapError.limitExceeded }
        return try JSONDecoder().decode(Self.self, from: bytes)
    }
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: type) { try JSONEncoder().encode($0) }
            .visibility(.ownProcess)
    }
}

nonisolated enum MapDrop: Transferable {
    case stencil(StencilTransfer)
    case url(URL)

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: StencilTransfer.type) { bytes in
            Self.stencil(try StencilTransfer.decode(bytes))
        }.visibility(.ownProcess)
        ProxyRepresentation(importing: { (url: URL) in Self.url(url) })
    }
}

extension EditorSession {
    func stencilTransfer(_ stencil: Stencil) -> StencilTransfer {
        StencilTransfer(stencil: stencil, window: dragSessionID, revision: document.revision)
    }

    @discardableResult
    func dropStencil(_ ticket: StencilTransfer, at local: CGPoint) -> Bool {
        guard ticket.window == dragSessionID, ticket.revision == document.revision,
            CGRect(origin: .zero, size: viewport).contains(local), !overviewFrame.contains(local)
        else { return false }
        let destination = document.file.map.arrangement.snapped(camera.world(local))
        guard destination.isMapPoint else { return false }
        return placeAtPointer { insertStencil(ticket.stencil, at: destination) }
    }

    @discardableResult
    func insertStencil(_ value: Stencil, at position: CGPoint? = nil) -> Bool {
        guard draft == nil, !locking, !document.isLocked else { return false }
        activate(.map)
        if find.visible { closeFind() }
        let prior = document.revision
        switch value {
        case .center, .floating:
            useTool(.select)
            createRoot(value == .center ? .central : .floating, at: position)
        case .flow(let symbol):
            addFlow(symbol, at: position)
        }
        return draft != nil || prior != document.revision
    }
}

struct ShapePalette: View {
    let editor: EditorSession
    var body: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Stencil.allCases, id: \.self) { item in
                        if item == .flow(.terminal) { Divider().padding(.vertical, 6) }
                        Button {
                            editor.insertStencil(item)
                        } label: {
                            VStack(spacing: 3) {
                                preview(item).frame(width: 42, height: 25).accessibilityHidden(true)
                                Text(item.title).font(.caption).lineLimit(1)
                            }
                            .padding(.horizontal, 6).padding(.vertical, 5)
                            .frame(minWidth: 66)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                        .accessibilityLabel(item.title)
                        .help("Insert \(item.title) or drag it onto the map")
                        .accessibilityIdentifier("stencil-" + item.title)
                        .draggable(editor.stencilTransfer(item)) {
                            preview(item).frame(width: 74, height: 48).padding(8)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }.padding(.vertical, 5).padding(.horizontal, 6)
                    .disabled(editor.draft != nil || editor.locking)
            }
            .scrollIndicators(.visible)
            Divider().padding(.vertical, 10)
            Button("Hide Shape Palette", systemImage: "xmark.circle.fill") { editor.shapePalette = false }
                .labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary)
                .help("Hide Shape Palette").accessibilityIdentifier("stencil-close").padding(.trailing, 10)
        }
        .frame(height: 66)
        .background(.bar)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Shape Palette")
    }

    @ViewBuilder private func preview(_ item: Stencil) -> some View {
        switch item {
        case .center: Image(systemName: "rectangle.center.inset.filled").font(.title2)
        case .floating: Image(systemName: "textformat").font(.title2)
        case .flow(let symbol):
            Canvas { context, size in
                let ratio = min((size.width - 4) / symbol.size.width, (size.height - 4) / symbol.size.height)
                let span = CGSize(width: ratio * symbol.size.width, height: ratio * symbol.size.height)
                let drawing = FlowDrawing(
                    symbol, in: CGRect(center: CGPoint(x: size.width * 0.5, y: size.height * 0.5), size: span))
                context.fill(Path(drawing.border), with: .color(.accentColor.opacity(0.15)))
                context.stroke(Path(drawing.border), with: .foreground, lineWidth: 1.35)
                context.stroke(Path(drawing.detail), with: .foreground, lineWidth: 1.35)
            }
        }
    }
}
