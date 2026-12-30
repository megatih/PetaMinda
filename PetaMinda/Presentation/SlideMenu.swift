import AppKit
import MindaCore
import SwiftUI

struct DeckMenu: View {
    let editor: EditorSession
    private var show: SlideSession { editor.presentation }
    var body: some View {
        let library = editor.document.file.map.presentations
        if !library.decks.isEmpty {
            Picker(
                "Presentation",
                selection: Binding(
                    get: { show.deck?.id }, set: { if let id = $0 { activate(); editor.chooseDeck(id) } })
            ) {
                ForEach(library.decks) { deck in
                    Text(deck.name + (library.preferred == deck.id ? " (Default)" : "")).tag(Optional(deck.id))
                }
            }.labelsHidden().pickerStyle(.inline)
            Divider()
        }
        Button("New Presentation…", systemImage: "plus") { open(.new) }
        if show.suggested {
            Button("Keep Suggested Slides", systemImage: "square.and.arrow.down") {
                activate(); editor.saveSuggestedDeck()
            }
        }
        Button("Rename…", systemImage: "pencil") { open(.rename) }
        Button("Duplicate…", systemImage: "plus.square.on.square") { open(.copy) }
        Button("Details…", systemImage: "info.circle") { open(.details) }
        Button("Set as Default", systemImage: "star") {
            activate(); editor.makeDefaultDeck()
        }
        .disabled(show.suggested || library.preferred == show.deck?.id)
        Divider()
        Button("Delete Presentation", systemImage: "trash", role: .destructive) {
            activate(); editor.deleteDeck()
        }
        .disabled(show.suggested)
    }
    private func activate() { editor.activate(.presentation) }
    private func open(_ dialog: SlideDialog) { activate(); show.dialog = dialog }
}

struct AddSlidesMenu: View {
    let editor: EditorSession
    var body: some View {
        Button("Choose on Map…", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
            editor.openSlideSource()
        }
        .disabled(editor.scene == nil || editor.presentation.deck == nil)
        Button("Overview", systemImage: "viewfinder") { add(.overview) }
        Group {
            Button("Selected Ideas", systemImage: "rectangle.badge.plus") { add(.ideas) }
            Button("Ideas with Descendants", systemImage: "list.bullet.indent") { add(.subtree) }
            Button("Connected Ideas", systemImage: "arrow.triangle.branch") { add(.related) }
            Button("Insert at Position…") {
                editor.activate(.presentation); editor.presentation.dialog = .insert
            }
        }.disabled(!editor.hasSelection)
        Divider()
        Button("Add Missing Ideas") { complete(false) }
        Button("Include Folded Ideas") { complete(false, folded: true) }
        Button("Fill Gaps in Place") {
            editor.activate(.presentation); editor.completeGaps()
        }
        Button("Complete Selected Branches") {
            editor.activate(.presentation); editor.completeGaps(subtree: true)
        }
        .disabled(!editor.hasSelection)
        Button("Complete and Reorder") { complete(true) }
    }
    private func add(_ type: SlideInsertion) { editor.activate(.presentation); editor.addSlides(type) }
    private func complete(_ order: Bool, folded: Bool = false) {
        editor.activate(.presentation); editor.completeSlides(reorder: order, includingFolded: folded)
    }
}

struct SlideActions: View {
    let editor: EditorSession
    var context: Set<UUID>?
    private var show: SlideSession { editor.presentation }
    private var chosen: Set<UUID> { context ?? show.selected }
    private var chosenSlides: [MapSlide] { show.deck?.slides.filter { chosen.contains($0.id) } ?? [] }
    private var canGroup: Bool {
        guard context != nil else { return show.canGroup }
        let slides = chosenSlides
        let targets = slides.flatMap(\.targets)
        return slides.count > 1 && Set(targets).count == targets.count && !slides.contains(where: \.overview)
    }
    private var canSeparate: Bool {
        context == nil ? show.canSeparate : chosenSlides.contains { $0.targets.count > 1 }
    }
    private var selection: IndexSet {
        guard let context, let deck = show.deck else { return show.indices }
        return IndexSet(deck.slides.indices.filter { context.contains(deck.slides[$0].id) })
    }
    var body: some View {
        Button("Edit Presenter Notes…", systemImage: "note.text") {
            activate(); show.dialog = .notes
        }.disabled(chosen.count != 1)
        Button("Group Slides", systemImage: "rectangle.3.group") {
            activate(); editor.groupSlides()
        }.disabled(!canGroup)
        Button("Ungroup Slides", systemImage: "square.split.2x2") {
            activate(); editor.ungroupSlides()
        }.disabled(!canSeparate)
        Menu("Move Slides") {
            Group {
                Button("To Beginning") { move(0) }
                Button("Up") { move((selection.first ?? 0) - 1) }
            }.disabled(selection.first == 0)
            Group {
                Button("Down") { move((selection.last ?? 0) + 2) }
                Button("To End") { move(show.count) }
            }.disabled(selection.last == show.count - 1)
            Button("To Position…") {
                activate(); show.dialog = .move
            }
        }.disabled(chosen.isEmpty)
        Button("Duplicate Slides", systemImage: "plus.square.on.square") {
            activate(); editor.duplicateSlides()
        }
        .disabled(chosen.isEmpty)
        Button("Delete Slides", systemImage: "trash", role: .destructive) {
            activate(); editor.removeSlides()
        }
        .disabled(chosen.isEmpty)
    }
    private func activate() {
        editor.activate(.presentation); if let context, context != show.selected { editor.selectSlides(context) }
    }
    private func move(_ i: Int) { activate(); editor.moveSlides(to: i) }
}

struct PresentationMenu: View {
    let editor: EditorSession
    private var show: SlideSession { editor.presentation }
    var body: some View {
        Menu("Play", systemImage: "play.fill") {
            Button("From Current Slide") { editor.play() }
            Button("From Beginning") { editor.play(fromStart: true) }
            Button("Use Slide Timings") { editor.play(.automatic, fromStart: true) }
            Button("Loop in Kiosk Mode") { editor.play(.kiosk, fromStart: true) }
            Divider()
            Button("Presenter Display") { editor.play(presenter: true) }
            Button("Rehearse with Timings") { editor.play(.automatic, fromStart: true, presenter: true) }
            Menu("Audience Display") {
                Picker(
                    "Audience Display", selection: Binding(get: { show.displayID }, set: { show.displayID = $0 })
                ) {
                    Text("Automatic").tag(UInt32?.none)
                    ForEach(NSScreen.screens, id: \.displayNumber) { screen in
                        Text(screen.localizedName).tag(Optional(screen.displayNumber))
                    }
                }.pickerStyle(.inline).labelsHidden()
            }
        }.disabled(show.scene == nil)
        Button("Export Presentation…", systemImage: "square.and.arrow.up") {
            activate(); show.exporting = true
        }.disabled(show.scene == nil)
        Divider()
        Menu("Presentations") { DeckMenu(editor: editor) }
        Menu("Add Slides", systemImage: "plus") { AddSlidesMenu(editor: editor) }
        Button("Go to Slide…", systemImage: "number") {
            activate(); show.dialog = .jump
        }.disabled(show.count == 0)
        Menu("Select Slides") {
            Button("All") { editor.selectRelatedSlides(.all) }
            Button("None") { editor.selectRelatedSlides(.none) }
            Button("Invert Selection") { editor.selectRelatedSlides(.inverse) }
            Button("Descendants") { editor.selectRelatedSlides(.descendants) }
            Button("Siblings") { editor.selectRelatedSlides(.siblings) }
        }
        SlideActions(editor: editor)
        Divider()
        Button(show.showNotes ? "Hide Presenter Notes" : "Show Presenter Notes") {
            activate(); show.showNotes.toggle()
        }
        Button(show.showNavigator ? "Hide Navigator" : "Show Navigator") {
            activate(); show.showNavigator.toggle()
        }
        Button("Slide Inspector", systemImage: "slider.horizontal.3") { inspect(false) }
        Button("Presentation Settings", systemImage: "gearshape") { inspect(true) }
    }
    private func activate() { editor.activate(.presentation) }
    private func inspect(_ deck: Bool) { activate(); show.inspectingDeck = deck; editor.inspector = true }
}
