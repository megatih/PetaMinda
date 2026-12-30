import AppKit
import CoreGraphics
import MindaGeometry
import SwiftUI

struct PrintPreview: View {
    let job: PrintJob
    let document: CGPDFDocument
    @Binding var page: Int
    @Binding var zoom: CGFloat
    @Binding var guides: Bool

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let size = job.layout.size
                let factor =
                    min((proxy.size.width - 42) / size.width, (proxy.size.height - 42) / size.height) * zoom
                let frame = job.layout.content
                ScrollView([.vertical, .horizontal]) {
                    PaperCanvas(document: document, page: page, frame: guides ? frame : nil)
                        .frame(width: max(1, size.width * factor), height: max(1, size.height * factor))
                        .shadow(color: .black.opacity(0.17), radius: 5, y: 2)
                        .padding(18)
                        .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Preview of \(job.name), page \(page+1) of \(job.count)")
                        .accessibilityValue(
                            "\(Double(zoom).formatted(.percent.precision(.fractionLength(0)))) of fitted size")
                }.defaultScrollAnchor(.center)
            }
            .background(Color(nsColor: .underPageBackgroundColor))
            HStack(spacing: 10) {
                Button("Previous Page", systemImage: "chevron.backward") { page = max(0, page - 1) }
                    .disabled(page == 0).help("Previous page").accessibilityIdentifier("paper-previous")
                Text("\(page+1) of \(job.count)").monospacedDigit().accessibilityLabel(
                    "Page \(page+1) of \(job.count)")
                Button("Next Page", systemImage: "chevron.forward") { page = min(job.count - 1, page + 1) }
                    .disabled(page + 1 >= job.count).help("Next page").accessibilityIdentifier("paper-next")
                Spacer()
                Toggle("Show Printable Area", systemImage: "rectangle.dashed", isOn: $guides)
                    .toggleStyle(.button).help("Show the drawing area in the preview")
                Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom = max(0.5, zoom / 1.25) }
                    .disabled(zoom <= 0.5).help("Zoom out")
                Button("Fit") { zoom = 1 }.help("Fit the page in the preview")
                Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom = min(8, zoom * 1.25) }
                    .disabled(zoom >= 8).help("Zoom in")
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless).padding(.horizontal, 16).frame(height: 44)
        }
    }
}

/// Use the actual PDF page to preserve text quality at every preview zoom.
/// The optional margin guide never enters the document.
private struct PaperCanvas: View {
    let document: CGPDFDocument
    let page: Int
    let frame: CGRect?
    var body: some View {
        Canvas(opaque: true) { context, size in
            context.withCGContext { cg in
                let bounds = CGRect(origin: .zero, size: size)
                cg.setFillColor(.white)
                cg.fill(bounds)
                guard let page = document.page(at: page + 1) else { return }
                cg.translateBy(x: 0, y: size.height)
                cg.scaleBy(x: 1, y: -1)
                cg.concatenate(
                    page.getDrawingTransform(.mediaBox, rect: bounds, rotate: 0, preserveAspectRatio: true))
                cg.drawPDFPage(page)
                if let guide = frame {
                    let sheet = page.getBoxRect(.mediaBox)
                    let factor = sheet.width / max(1, bounds.width)
                    cg.setStrokeColor(NSColor.systemBlue.cgColor)
                    cg.setLineWidth(factor)
                    cg.setLineDash(phase: 0, lengths: [4 * factor, 3 * factor])
                    cg.stroke(
                        CGRect(
                            x: guide.minX, y: sheet.height - guide.maxY, width: guide.width, height: guide.height))
                }
            }
        }
    }
}
