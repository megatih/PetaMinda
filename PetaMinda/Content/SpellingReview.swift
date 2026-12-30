import AppKit
import MindaCore
import SwiftUI

@Observable final class SpellingReview: Identifiable {
    struct Correction {
        let id: IdeaID
        let title: String
        let word: String
        let range: NSRange
        let suggestions: [String]
    }
    typealias Check = (String, Int) -> (NSRange, [String])?
    private weak var editor: EditorSession?
    private let tag: Int
    private let check: Check
    private let order: [IdeaID]
    private var position = 0
    private var offset = 0
    private var closed = false
    private(set) var current: Correction?
    var replacement = ""

    init(editor: EditorSession, check: Check? = nil) {
        self.editor = editor
        let tag = NSSpellChecker.uniqueSpellDocumentTag()
        self.tag = tag
        order = (try? editor.document.file.map.index().traversal) ?? []
        let language = Preferences.shared.spellingLanguage
        self.check =
            check ?? { title, start in
                let checker = NSSpellChecker.shared
                let range = checker.checkSpelling(
                    of: title, startingAt: start, language: language, wrap: false, inSpellDocumentWithTag: tag,
                    wordCount: nil)
                guard range.location != NSNotFound, range.length > 0 else { return nil }
                return (
                    range,
                    checker.guesses(
                        forWordRange: range, in: title, language: language, inSpellDocumentWithTag: tag)
                        ?? []
                )
            }
    }

    func advance(ignore: Bool = false) {
        guard let editor, !closed else { return }
        if let current, ignore { NSSpellChecker.shared.ignoreWord(current.word, inSpellDocumentWithTag: tag) }
        current = nil
        let map = editor.document.file.map
        guard let index = try? map.index() else { return }
        while order.indices.contains(position) {
            let id = order[position]
            if let i = index.positions[id] {
                let title = map.ideas[i].title
                if offset < title.utf16.count, let (range, guesses) = check(title, offset),
                    range.location >= offset, range.length > 0, let found = Range(range, in: title)
                {
                    let word = String(title[found])
                    current = Correction(id: id, title: title, word: word, range: range, suggestions: guesses)
                    replacement = guesses.first ?? word
                    offset = NSMaxRange(range)
                    editor.visitMatches([id])
                    return
                }
            }
            position += 1
            offset = 0
        }
    }
    func correct() {
        guard let editor, let current, !replacement.isEmpty, let range = Range(current.range, in: current.title)
        else { return }
        guard editor.document.file.map.idea(current.id)?.title == current.title else {
            offset = 0
            advance()
            return
        }
        let corrected = current.title.replacingCharacters(in: range, with: replacement)
        guard
            editor.edit(
                "Correct Spelling", reflow: true,
                { file in
                    try file.map.modify(current.id) {
                        $0.title = corrected; $0.richTitle = nil; $0.labelRuns = nil
                    }
                })
        else { return }
        offset = current.range.location + replacement.utf16.count
        advance()
    }
    func close() {
        guard !closed else { return }
        NSSpellChecker.shared.closeSpellDocument(withTag: tag)
        closed = true
        editor?.revealed = []
        editor?.reproject()
    }
}

extension EditorSession {
    func checkSpelling() {
        guard draft == nil, spelling == nil else { return }
        if find.visible { closeFind() }
        let checker = SpellingReview(editor: self)
        spelling = checker
        checker.advance()
    }
}

struct SpellingSheet: View {
    @Bindable var review: SpellingReview
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Check Spelling in Titles").font(.title2.bold())
            if let correction = review.current {
                Text(correction.title).lineLimit(3).foregroundStyle(.secondary)
                Text("Review “\(correction.word)”").font(.headline)
                TextField("Correction", text: $review.replacement)
                if !correction.suggestions.isEmpty {
                    Picker("Suggestions", selection: $review.replacement) {
                        if !correction.suggestions.contains(review.replacement) {
                            Text("Custom").tag(review.replacement)
                        }
                        ForEach(correction.suggestions, id: \.self) { Text($0).tag($0) }
                    }
                }
            } else {
                Label("Spelling review complete", systemImage: "checkmark.circle")
            }
            Divider()
            HStack {
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                if review.current != nil {
                    Button("Ignore All") { review.advance(ignore: true) }
                    Button("Skip") { review.advance() }
                    Button("Change") { review.correct() }.keyboardShortcut(.defaultAction)
                        .disabled(review.replacement.isEmpty || review.replacement == review.current?.word)
                }
            }
        }.padding(24).frame(width: 455).onDisappear { review.close() }
    }
}
