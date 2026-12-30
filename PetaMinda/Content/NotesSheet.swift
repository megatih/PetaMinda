import AppKit
import MindaCore
import SwiftUI
import UniformTypeIdentifiers

struct NotesSheet: View {
    let editor: EditorSession
    let owner: Idea
    @Environment(\.dismiss) private var dismiss
    @State private var pad = WritingPad()
    @State private var address = ""
    @State private var choosingLink = false
    @State private var ink = Color.primary
    @State private var problem: String?
    @State private var initial: MapNote?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ContentHeading(.notes, title: owner.title)
            VStack(spacing: 0) {
                tools
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(.quaternary.opacity(0.4))
                Divider()
                WritingSurface(pad: pad, note: owner.content.note)
            }
            .background(.background)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
            .frame(minHeight: 235)
            if let problem { Text(problem).foregroundStyle(.red) }
            HStack {
                Menu("Export", systemImage: "square.and.arrow.up") {
                    Button("Rich Text…") { export(rich: true) }
                    Button("Plain Text…") { export(rich: false) }
                }.fixedSize()
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    guard let target = editor.document.file.map.idea(owner.id), target.content.note == initial
                    else {
                        problem = LocalIssue.stale.localizedDescription
                        return
                    }
                    editor.writeNote(pad.note, to: owner.id)
                    if let issue = editor.issue { problem = issue; editor.issue = nil } else { dismiss() }
                }.keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("note-apply")
            }
        }
        .padding(22)
        .frame(
            minWidth: 590, idealWidth: 650, maxWidth: .infinity, minHeight: 400, idealHeight: 465,
            maxHeight: .infinity
        )
        .onAppear { initial = owner.content.note }
        .interactiveDismissDisabled()
    }

    private var tools: some View {
        HStack(spacing: 7) {
            Button("Show Fonts", systemImage: "textformat.size") {
                pad.focus()
                NSFontManager.shared.orderFrontFontPanel(nil)
            }.help("Show Fonts")
            ColorPicker("Text Color", selection: $ink, supportsOpacity: false)
                .labelsHidden().fixedSize().help("Text color")
                .onChange(of: ink) { _, value in pad.color(NSColor(value)) }
            Divider().frame(height: 18)
            Button("Bold", systemImage: "bold") { pad.trait(.boldFontMask) }
                .accessibilityIdentifier("note-bold").help("Bold").keyboardShortcut(
                    choosingLink ? nil : KeyboardShortcut("b"))
            Button("Italic", systemImage: "italic") { pad.trait(.italicFontMask) }.help("Italic").keyboardShortcut(
                choosingLink ? nil : KeyboardShortcut("i"))
            Button("Underline", systemImage: "underline") { pad.mark(.underlineStyle) }.help("Underline")
                .keyboardShortcut(choosingLink ? nil : KeyboardShortcut("u"))
            Button("Strikethrough", systemImage: "strikethrough") { pad.mark(.strikethroughStyle) }.help(
                "Strikethrough")
            Button("Highlight", systemImage: "highlighter") { pad.mark(.backgroundColor) }.help("Highlight")
            Divider().frame(height: 18)
            Menu("Alignment", systemImage: "text.alignleft") {
                Button("Align Left", systemImage: "text.alignleft") { pad.align(.left) }
                Button("Center", systemImage: "text.aligncenter") { pad.align(.center) }
                Button("Align Right", systemImage: "text.alignright") { pad.align(.right) }
                Button("Justify", systemImage: "text.justify") { pad.align(.justified) }
            }.fixedSize().help("Paragraph alignment")
            Menu("List", systemImage: "list.bullet") {
                Button("Bullets", systemImage: "list.bullet") { pad.list(numbered: false) }
                Button("Numbered", systemImage: "list.number") { pad.list(numbered: true) }
            }.fixedSize().help("Format selected paragraphs")
            Button("Link", systemImage: "link") {
                address = pad.currentLink; choosingLink = true
            }
            .help("Add a web link")
            .popover(isPresented: $choosingLink) {
                VStack(alignment: .leading) {
                    TextField("Web address", text: $address).frame(width: 300)
                    HStack {
                        Button("Remove") {
                            pad.link(nil); choosingLink = false
                        }
                        Spacer()
                        let url = MapLink(name: address, kind: .web, address: address).externalURL
                        Button("Add Link") {
                            pad.link(url); choosingLink = false
                        }.disabled(url == nil)
                    }
                }.padding()
            }
            Spacer()
            Button("Clear Formatting", systemImage: "textformat.alt") { pad.plain() }.help("Clear formatting")
            Button("Find", systemImage: "magnifyingglass") { pad.find() }.help("Find in note")
        }
        .buttonStyle(.borderless)
        .labelStyle(.iconOnly)
    }

    private func export(rich: Bool) {
        let note = pad.note
        Task {
            do {
                let data = try rich ? NoteText.rtf(note) : Data(note.text.utf8)
                try await LocalFiles.save(
                    data, name: rich ? "Notes.rtf" : "Notes.txt", types: rich ? [.rtf] : [.plainText])
            } catch { problem = error.localizedDescription }
        }
    }
}

struct WritingSurface: NSViewRepresentable {
    let pad: WritingPad
    let note: MapNote?
    var title: TitleDraft? = nil
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let text = NoteEditor(frame: .zero)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        text.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.textContainer?.containerSize = CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        text.textContainer?.widthTracksTextView = true
        text.isRichText = true
        text.allowsUndo = true
        text.usesFontPanel = true
        text.usesFindBar = true
        text.isAutomaticLinkDetectionEnabled = false
        text.isAutomaticDataDetectionEnabled = false
        text.isContinuousSpellCheckingEnabled = true
        text.importsGraphics = false
        text.isAutomaticTextCompletionEnabled = false
        text.textContainerInset = CGSize(width: 13, height: 14)
        text.setAccessibilityLabel(title == nil ? String(localized: "Note") : String(localized: "Idea title"))
        text.setAccessibilityIdentifier(title == nil ? "note-text" : "styled-title")
        text.delegate = pad
        if let title {
            pad.title = title
            let field = title.background
            text.drawsBackground = true
            text.backgroundColor = field
            text.insertionPointColor = NSColor.ideaColor(title.idea.style.text)
            text.textStorage?.setAttributedString(title.attributed())
            text.typingAttributes = title.typing
            text.setSelectedRange(NSRange(location: text.string.utf16.count, length: 0))
        } else if let note {
            text.textStorage?.setAttributedString(NoteText.attributed(note))
        } else {
            text.font = .systemFont(ofSize: 15); text.textColor = .textColor
        }
        scroll.documentView = text
        pad.text = text
        pad.refreshTitle()
        return scroll
    }
    func updateNSView(_ view: NSScrollView, context: Context) {}
}

private final class NoteEditor: NSTextView {
    private let localHistory = UndoManager()
    override var undoManager: UndoManager? { localHistory }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window { window.makeFirstResponder(self) }
    }
}

final class WritingPad: NSObject, NSTextViewDelegate {
    var title: TitleDraft?
    let titleStyle = TitleSelection()
    weak var text: NSTextView?
    var note: MapNote { text.map { NoteText.read($0.attributedString()) } ?? MapNote("") }
    var currentLink: String {
        guard let text, let content = text.textStorage, content.length > 0 else { return "" }
        return
            (content.attribute(
                .link, at: min(text.selectedRange().location, content.length - 1), effectiveRange: nil) as? URL)?
            .absoluteString ?? ""
    }
    func focus() { if let text { text.window?.makeFirstResponder(text) } }
    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        guard title == nil else { return true }
        guard let raw = (link as? URL)?.absoluteString ?? link as? String,
            let url = MapLink(name: raw, kind: .web, address: raw).externalURL
        else { return true }
        NSWorkspace.shared.open(url)
        return true
    }

    func transform(_ apply: (inout [NSAttributedString.Key: Any]) -> Void) {
        guard let text, let storage = text.textStorage else { return }
        let range = text.selectedRange()
        focus()
        if range.length == 0 {
            var result = text.typingAttributes
            apply(&result)
            text.typingAttributes = result
            return
        }
        guard text.shouldChangeText(in: range, replacementString: nil) else { return }
        let source = storage.attributedSubstring(from: range)
        let destination = NSMutableAttributedString(attributedString: source)
        source.enumerateAttributes(in: NSRange(location: 0, length: source.length)) { old, run, _ in
            var attrs = old
            apply(&attrs)
            destination.setAttributes(attrs, range: run)
        }
        storage.replaceCharacters(in: range, with: destination)
        text.didChangeText()
        text.setSelectedRange(range)
    }

    func plain() {
        transform { $0 = [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.textColor] }
    }
    func color(_ value: NSColor) { transform { $0[.foregroundColor] = value } }
    func trait(_ mask: NSFontTraitMask) {
        let fonts = NSFontManager.shared
        var remove: Bool?
        transform { attributes in
            let font = attributes[.font] as? NSFont ?? .systemFont(ofSize: 15)
            if remove == nil { remove = fonts.traits(of: font).contains(mask) }
            attributes[.font] =
                remove == true ? fonts.convert(font, toNotHaveTrait: mask) : fonts.convert(font, toHaveTrait: mask)
        }
    }
    func mark(_ key: NSAttributedString.Key) {
        var remove: Bool?
        transform { attributes in
            if remove == nil { remove = attributes[key] != nil }
            if remove == true {
                attributes[key] = nil
            } else if key == .backgroundColor {
                attributes[key] = NSColor.ideaColor("#FFF3A4")
            } else {
                attributes[key] = NSUnderlineStyle.single.rawValue
            }
        }
    }
    func align(_ alignment: NSTextAlignment) {
        focus()
        if let text {
            text.setAlignment(
                alignment, range: (text.string as NSString).paragraphRange(for: text.selectedRange()))
        }
    }
    func link(_ url: URL?) {
        if let text, text.selectedRange().length == 0, let url {
            let label = NSAttributedString(
                string: url.absoluteString, attributes: text.typingAttributes.merging([.link: url]) { _, b in b })
            text.insertText(label, replacementRange: text.selectedRange())
        } else {
            transform { $0[.link] = url }
        }
        focus()
    }
    func list(numbered: Bool) {
        guard let text else { return }
        let range = (text.string as NSString).paragraphRange(for: text.selectedRange())
        let result = NSMutableAttributedString(
            attributedString: text.attributedString().attributedSubstring(from: range))
        var line = 1, offset = 0
        repeat {
            let marker = numbered ? "\(line). " : "• "
            let style =
                offset < result.length ? result.attributes(at: offset, effectiveRange: nil) : text.typingAttributes
            result.insert(NSAttributedString(string: marker, attributes: style), at: offset)
            offset = NSMaxRange(
                (result.string as NSString).paragraphRange(for: NSRange(location: offset, length: 0)))
            line += 1
        } while offset < result.length
        text.insertText(result, replacementRange: range)
        focus()
    }

    func find() {
        focus()
        let item = NSMenuItem()
        item.tag = NSTextFinder.Action.showFindInterface.rawValue
        text?.performTextFinderAction(item)
    }
}
