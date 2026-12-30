import AppKit
import MindaCore

extension OfficeReport {
    func binaryWord() throws -> Data {
        let output = NSMutableAttributedString()
        for item in topics {
            try Task.checkCancellation()
            let style = NSMutableParagraphStyle()
            style.headerLevel = min(item.level, 6)
            style.paragraphSpacingBefore = 9
            if options.indented {
                style.firstLineHeadIndent = CGFloat(item.level) * 15
                style.headIndent = style.firstLineHeadIndent
            }
            let size: CGFloat = [26, 20, 16, 14][min(3, item.level)]
            let number = options.numbered && item.level > 0 ? item.number + "  " : ""
            let heading = NSAttributedString(
                string: number + item.label + "\n",
                attributes: [.font: NSFont.boldSystemFont(ofSize: size), .paragraphStyle: style])
            output.append(heading)
            if !item.notes.isEmpty {
                let font = NSFont(name: options.bodyFont, size: 11) ?? NSFont.systemFont(ofSize: 11)
                output.append(NSAttributedString(string: item.notes + "\n", attributes: [.font: font]))
            }
            guard output.length <= 8_000_000 else { throw MapError.limitExceeded }
        }
        let data = try output.data(
            from: NSRange(location: 0, length: output.length),
            documentAttributes: [
                .documentType: NSAttributedString.DocumentType.docFormat, .author: "PetaMinda", .company: "",
                .title: title,
            ])
        guard data.count <= 32 * 1024 * 1024 else { throw MapError.limitExceeded }
        _ = try CompoundFile(data).read(["WordDocument"])
        return data
    }
}
