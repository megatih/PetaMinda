import AppKit
import MindaCore
import MindaRender
import SwiftUI

struct WelcomeView: View {
    @Environment(\.newDocument) private var newDocument
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openDocument) private var openDocument
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var libraryPanel: LibraryRoute?
    @State private var choosingOutline = false
    @State private var starter: MapFile?
    @State private var preview: CGImage?
    @State private var issue: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 12) {
                Spacer()
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 116, height: 116)
                    .accessibilityHidden(true)
                Text("PetaMinda")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text("A space for your ideas")
                    .foregroundStyle(.secondary)
                    .font(.title3)
                Spacer().frame(height: 8)
                VStack(spacing: 10) {
                    Button {
                        newDocument(MapDocument(Preferences.newMap()))
                        dismissWindow()
                    } label: {
                        Label("New Mind Map", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("welcome-new")
                    .keyboardShortcut(.defaultAction)
                    Button {
                        libraryPanel = .guides
                    } label: {
                        Label("Map Library…", systemImage: "books.vertical").frame(maxWidth: .infinity)
                    }.accessibilityIdentifier("welcome-library")
                        .help("Start with a guide or reuse a saved template")
                    Button {
                        ImportPanel.choose(openDocument, allowNative: true) { dismissWindow() }
                    } label: {
                        Label("Open…", systemImage: "folder").frame(maxWidth: .infinity)
                    }.accessibilityIdentifier("welcome-open")
                    Button {
                        ImportPanel.choose(openDocument) { dismissWindow() }
                    } label: {
                        Label("Import IMX or IMTX…", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("welcome-import")
                    Button {
                        choosingOutline = true
                    } label: {
                        Label("Import Other Format…", systemImage: "doc.badge.plus").frame(maxWidth: .infinity)
                    }.accessibilityIdentifier("welcome-other")
                        .help("Import an outline or another mind map format")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .frame(width: 214)
                Spacer()
            }
            .frame(width: 325)
            Divider()
            VStack(alignment: .leading, spacing: 16) {
                Text("Explore a map").font(.title2.bold())
                if let preview {
                    Image(decorative: preview, scale: 2)
                        .resizable().scaledToFit()
                        .clipShape(.rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
                } else {
                    ProgressView().frame(width: 376, height: 245)
                }
                Text("A weekend by rail").font(.headline)
                Text("Double-click an idea to rename it. Press Shift-Command-B to add a branch.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Button("Try This Map") {
                        if let starter {
                            newDocument(MapDocument(starter))
                            dismissWindow()
                        }
                    }
                    .controlSize(.large)
                    .disabled(starter == nil)
                    .accessibilityIdentifier("welcome-sample")
                    Button("Browse Examples…", systemImage: "square.grid.2x2") { openWindow(id: "examples") }
                        .controlSize(.large)
                        .accessibilityIdentifier("welcome-examples")
                        .help("Explore 60 illustrated example maps")
                }
            }
            .padding(.horizontal, 30)
            .frame(width: 446, height: 492)
            .background(.background.secondary)
        }
        .frame(height: 492)
        .modifier(LibraryFlow(panel: $libraryPanel, editor: nil, complete: { dismissWindow() }))
        .modifier(OutlineImportFlow(choosing: $choosingOutline) { dismissWindow() })
        .task {
            do {
                let file = try Starter.rail()
                starter = file
                preview = try MapScene(file).image(size: CGSize(width: 1080, height: 660), padding: 40)
            } catch { issue = error.localizedDescription }
        }
        .alert(
            "Couldn’t open the sample",
            isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
        ) {
            Button("OK", role: .cancel) { issue = nil }
        } message: {
            Text(issue ?? "")
        }
    }
}

/// Original demonstration content, licensed under CC BY-SA 4.0.
enum Starter {
    static func rail() throws -> MapFile {
        var map = MindMap(title: "A weekend\nby rail")
        let root = map.ideas[0].id
        map.ideas[0].style.fill = "#115D63"
        map.ideas[0].style.text = "#FFFFFF"
        map.ideas[0].style.fontSize = 26
        map.ideas[0].size = CGSize(width: 196, height: 90)
        let branches: [(String, CGFloat, CGFloat, [String])] = [
            ("Route", 294, -181, ["Direct trains", "Seat by the sea", "Last train home"]),
            ("Stay", 304, 0, ["Station district", "Late check-in", "Bag drop"]),
            ("Explore", 294, 181, ["Harbor walk", "Market lunch", "Sunset ferry"]),
            ("Tickets", -294, 181, ["Rail passes", "Return fare", "Seat bookings"]),
            ("Pack", -304, 0, ["One backpack", "Rain jacket", "Folding map"]),
            ("Bring home", -294, -181, ["Field sketches", "Postcards", "A short film"]),
        ]
        for (title, x, y, children) in branches {
            let id = try map.add(to: root, title: title, at: CGPoint(x: x, y: y))
            try map.modify(id) { $0.style.fontSize = 25 }
            for (index, text) in children.enumerated() {
                let end = CGPoint(x: x + (x < 0 ? -176 : 176), y: y + CGFloat(index - 1) * 49)
                let child = try map.add(to: id, title: text, at: end)
                try map.modify(child) { $0.style.fontSize = 19 }
            }
        }
        return MapFile(map: map)
    }
}
