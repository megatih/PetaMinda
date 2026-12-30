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
            #expect(editor.document.revision == before)
            window.contentView = nil
        }
    }
}
