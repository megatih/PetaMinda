import AppKit
import MindaCore
import MindaFiles
import MindaGeometry
import MindaRender
import SwiftUI
import Testing
@testable import PetaMinda

@MainActor struct AppearanceTests {
    @Test func floatingControls() {
        for transparency in [false, true] {
            for contrast in [ColorSchemeContrast.standard, .increased] {
                for motion in [false, true] {
                    let appearance = CanvasControlStyle(
                        contrast: contrast, reducedTransparency: transparency,
                        reducedMotion: motion, interactive: true)
                    #expect(appearance.opaque == (transparency || contrast == .increased))
                    #expect(appearance.responds == (!appearance.opaque && !motion))
                    let hint = CanvasControlStyle(
                        contrast: contrast, reducedTransparency: transparency,
                        reducedMotion: motion, interactive: false)
                    #expect(!hint.responds && hint.opaque == appearance.opaque)
                }
            }
        }
    }

    @Test func floatingTextOnAuthoredPaper() throws {
        let window = PlanningCanvasTests().window()
        defer { window.close() }
        for dark in [false, true] {
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            for interactive in [false, true] {
                for paper in [Color.white, .black, .red] {
                    // In the interior of a primary label, avoid measuring an
                    // antialiased edge. Check actual text with the screen audit.
                    let sample = ZStack {
                        paper
                        Rectangle().fill(.primary).frame(width: 22, height: 16)
                            .frame(width: 160, height: 34)
                            .canvasControl(interactive: interactive)
                    }.environment(\.colorScheme, dark ? .dark : .light)
                        .frame(width: 200, height: 60)
                    let host = NSHostingView(rootView: sample)
                    window.contentView = host
                    window.setContentSize(CGSize(width: 200, height: 60))
                    host.layoutSubtreeIfNeeded()
                    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                    host.cacheDisplay(in: host.bounds, to: bitmap)
                    func light(at x: Int) throws -> CGFloat {
                        let pixel = try #require(
                            bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB))
                        func channel(_ input: CGFloat) -> CGFloat {
                            input <= 0.04045 ? input / 12.92 : pow((input + 0.055) / 1.055, 2.4)
                        }
                        return 0.2126 * channel(pixel.redComponent) + 0.7152 * channel(pixel.greenComponent)
                            + 0.0722 * channel(pixel.blueComponent)
                    }
                    let label = try light(at: bitmap.pixelsWide / 2)
                    let control = try light(at: bitmap.pixelsWide / 3)
                    let ratio = (max(label, control) + 0.05) / (min(label, control) + 0.05)
                    print(
                        "Overlay contrast \(dark ? "dark" : "light") \(paper) interactive \(interactive) ratio \(ratio)"
                    )
                    #expect(ratio >= 4.5, "Dark mode \(dark), paper \(paper), contrast \(ratio)")
                    window.contentView = nil
                }
            }
        }
    }

    @Test func mixedTitleAndGuidance() throws {
        _ = NSApplication.shared
        let editor = WorkspaceTests().sample()
        editor.edit("Arrange") { try $0.map.arrange() }
        let label = "駅の計画 · القاهرة · e\u{301} · 🧑🏽‍🔬"
        editor.select("a")
        editor.rename()
        editor.commit(label)
        let file = editor.document.file
        #expect(editor.current?.title == label)
        #expect(try NativePackage.decode(MapDocument.package(file)).map.ideas[1].title == label)
        #expect(try IMXReader.read(IMXWriter.write(file).data).map.ideas[1].title == label)
        let canvas = MapCanvas(editor: editor)
        canvas.refresh(scene: editor.scene, camera: editor.camera, selection: editor.selection, draft: nil)
        #expect(canvas.accessibilityValue() as? String == label)
        let edges = try #require(editor.scene?.labelBounds["a"])
        #expect(!edges.isEmpty && edges.width.isFinite)
        #expect(!BranchShortcut(fullAccess: true).canvasHint.contains("Tab"))
        #expect(BranchShortcut(fullAccess: false).canvasHint.contains("Tab"))
        #expect(BranchShortcut(fullAccess: true).hint.contains("Shift-Command-B"))
    }

    private func find(_ parent: NSView) -> MapCanvas? {
        if let canvas = parent as? MapCanvas { return canvas }
        for view in parent.subviews {
            if let canvas = find(view) { return canvas }
        }
        return nil
    }

    private func surface(_ parent: NSView, for workspace: Workspace) -> WorkspaceSurface? {
        if let view = parent as? WorkspaceSurface, view.targetPane?.1 == workspace,
            view.isAccessibilityEnabled(), !view.visibleRect.isEmpty { return view }
        for child in parent.subviews {
            if let view = surface(child, for: workspace) { return view }
        }
        return nil
    }

    @Test func resizeFocusedWorkspaces() async throws {
        let window = PlanningCanvasTests().window()
        defer { window.close() }
        let document = MapDocument(try Starter.rail())
        let root = ContentView(document: document)
            .environment(\.limitCanvasMotion, true)
            .dynamicTypeSize(.accessibility2)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        window.contentView = host
        let wide = CGSize(width: 1160, height: 760)
        window.setContentSize(wide)
        let clock = ContinuousClock()
        let ready = clock.now + .seconds(5)
        repeat {
            try await Task.sleep(for: .milliseconds(25))
            host.layoutSubtreeIfNeeded()
        } while (find(host)?.editor.viewport.width ?? 0) < 150 && clock.now < ready
        let editor = try #require(find(host)?.editor)
        let initial = document.revision
        let idea = try #require(document.file.map.ideas.first?.id)
        editor.select(idea)
        for workspace in Workspace.allCases {
            editor.changeWorkspace(workspace)
            let deadline = clock.now + .seconds(5)
            repeat {
                try await Task.sleep(for: .milliseconds(25))
                host.layoutSubtreeIfNeeded()
            } while surface(host, for: workspace) == nil && clock.now < deadline
            let active = try #require(surface(host, for: workspace))
            try #require(active.accessibilityPerformPress() && window.firstResponder === active)
            let selection = editor.selection
            let previous = active.visibleRect.size
            for size in [CGSize(width: 650, height: 425), wide] {
                window.setContentSize(size)
                let stop = clock.now + .seconds(3)
                repeat {
                    try await Task.sleep(for: .milliseconds(25))
                    host.layoutSubtreeIfNeeded()
                } while (active.visibleRect.size == previous) != (size == wide) && clock.now < stop
                #expect(host.bounds.size == size)
                #expect((active.visibleRect.size == previous) == (size == wide))
                #expect(active.visibleRect.width >= 90 && active.visibleRect.height >= 75)
                #expect(window.firstResponder === active && !active.focusRingMaskBounds.isEmpty)
                #expect(editor.selection == selection && document.revision == initial)
                print("Resize with reduced motion", workspace, active.visibleRect.size)
            }
        }
    }

    @Test func editorSizesAndContrast() async throws {
        let window = PlanningCanvasTests().window()
        defer { window.close() }
        let document = MapDocument(try Starter.rail())
        for (dark, direction, locale) in [
            (false, LayoutDirection.leftToRight, "en_US"),
            (true, .leftToRight, "ja_JP"), (false, .rightToLeft, "ar_EG"), (true, .rightToLeft, "ar_EG"),
        ] {
            let width: CGFloat = dark ? 650 : 1160
            let height: CGFloat = dark ? 425 : 760
            let size = CGSize(width: width, height: height)
            let appearance = try #require(NSAppearance(named: dark ? .accessibilityHighContrastDarkAqua : .aqua))
            window.appearance = appearance
            let view = ContentView(document: document)
                .environment(\.colorScheme, dark ? .dark : .light)
                .environment(\.locale, Locale(identifier: locale))
                .environment(\.layoutDirection, direction)
                .dynamicTypeSize(dark ? .accessibility1 : .large)
                .frame(width: width, height: height)
            let host = NSHostingView(rootView: view)
            host.frame = CGRect(origin: .zero, size: size)
            window.contentView = host
            window.setContentSize(size)
            host.layoutSubtreeIfNeeded()
            let clock = ContinuousClock()
            let until = clock.now + .seconds(5)
            while (find(host)?.editor.viewport.width ?? 0) < 150 && clock.now < until {
                try await Task.sleep(for: .milliseconds(20))
                host.layoutSubtreeIfNeeded()
            }
            let canvas = try #require(find(host))
            let editor = canvas.editor
            #expect(canvas.bounds.width >= 210 && canvas.bounds.height >= 130)
            #expect(canvas.bounds.width <= width && canvas.bounds.height <= height)
            #expect(!canvas.focusRingMaskBounds.isEmpty)
            #expect(editor.overviewOnLeft == (direction == .rightToLeft))
            editor.overview = true
            let scene = try #require(editor.scene)
            #expect(editor.camera.view(scene.bounds).intersects(canvas.bounds))
            let before = editor.document.revision
            let copy = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: copy)
            #expect(copy.pixelsWide >= Int(width) && copy.pixelsHigh >= Int(height))
            var seen = Set<Workspace>()
            for workspace in Workspace.allCases {
                editor.changeWorkspace(workspace)
                let deadline = clock.now + .seconds(5)
                repeat {
                    try await Task.sleep(for: .milliseconds(25))
                    host.layoutSubtreeIfNeeded()
                } while surface(host, for: workspace) == nil && clock.now < deadline
                let active = try #require(surface(host, for: workspace), "Missing \(workspace) at \(size)")
                #expect(active.accessibilityLabel()?.isEmpty == false)
                #expect(active.accessibilityPerformPress() && window.firstResponder === active)
                #expect(!active.focusRingMaskBounds.isEmpty)
                #expect(active.visibleRect.width >= 90 && active.visibleRect.height >= 75)
                #expect(active.visibleRect.width <= width && active.visibleRect.height <= height)
                host.cacheDisplay(in: host.bounds, to: copy)
                #expect(editor.spaces.active == workspace && editor.document.revision == before)
                print("Rendered \(workspace) \(locale) dark \(dark) at \(size), visible \(active.visibleRect)")
                seen.insert(workspace)
            }
            #expect(seen == Set(Workspace.allCases))
            #expect(editor.document.revision == before)
            window.contentView = nil
        }
    }
}
