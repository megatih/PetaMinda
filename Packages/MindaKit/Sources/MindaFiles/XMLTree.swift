import CoreGraphics
import Foundation
import MindaCore

/// Compact, bounded representation for legacy property lists. Never resolve external resources.
final class XMLTree {
    let name: String
    var attributes: [String: String]
    var text = ""
    var initialText = ""
    var followingText = ""
    var children: [XMLTree] = []

    init(_ name: String, _ attributes: [String: String] = [:]) {
        self.name = name
        self.attributes = attributes
    }

    subscript(_ key: String) -> String? { attributes[key] }

    func child(_ name: String) -> XMLTree? {
        children.first { $0.name == name }
    }

    func required(_ key: String) throws -> String {
        guard let value = attributes[key], !value.isEmpty else { throw MapError.invalidGraph }
        return value
    }

    func number(_ key: String, default fallback: CGFloat = 0) throws -> CGFloat {
        guard let value = attributes[key] else { return fallback }
        guard let n = Double(value), n.isFinite else { throw MapError.invalidGraph }
        return n
    }

    func point() throws -> CGPoint { try CGPoint(x: number("x"), y: number("y")) }

    func rect() throws -> CGRect {
        try CGRect(origin: point(), size: CGSize(width: number("width"), height: number("height")))
    }

    func controlPoints() throws -> [CGPoint] {
        try child("Array")?.children.filter { $0.name == "mxPoint" }.map { try $0.point() } ?? []
    }

    static func read(_ bytes: Data) throws -> XMLTree {
        guard bytes.count <= 64 * 1024 * 1024 else { throw MapError.limitExceeded }
        guard let source = String(data: bytes, encoding: .utf8),
            !source.contains("\0"), !source.contains("<!DOCTYPE"), !source.contains("<!ENTITY")
        else {
            throw MapError.invalidFile
        }
        let parser = XMLParser(data: bytes)
        let receiver = Receiver()
        parser.delegate = receiver
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        guard parser.parse(), parser.parserError == nil, receiver.stack.count == 1,
            receiver.document.children.count == 1, let root = receiver.document.children.first
        else {
            throw MapError.invalidFile
        }
        return root
    }

    private final class Receiver: NSObject, XMLParserDelegate {
        let document = XMLTree("")
        lazy var stack = [document]
        var remaining = 1_000_000

        func parser(
            _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
            qualifiedName: String?, attributes: [String: String]
        ) {
            remaining -= 1
            guard remaining >= 0, stack.count <= 80, attributes.count < 512 else {
                parser.abortParsing()
                return
            }
            let element = XMLTree(name, attributes)
            stack.last?.children.append(element)
            stack.append(element)
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?)
        {
            if stack.count > 1 { stack.removeLast() }
        }

        func parser(_ parser: XMLParser, foundCharacters text: String) {
            guard let node = stack.last else { return }
            if let previous = node.children.last {
                previous.followingText.append(text)
            } else {
                node.initialText.append(text)
            }
            node.text.append(text)
        }

        func parser(_ parser: XMLParser, foundCDATA data: Data) {
            self.parser(parser, foundCharacters: String(decoding: data, as: UTF8.self))
        }
    }
}
