import AppKit
import Foundation
import MindaCore
import MindaGeometry
import MindaRender
import QuartzCore
import SwiftUI
import Testing

@testable import PetaMinda

/// A separate Release host. No pointer events, system preference changes,
/// private documents or other windows are involved.
@MainActor
final class LiveWindow: NSObject {
    private struct Movement {
        let time: TimeInterval
        let camera: Camera
        let revision: UUID
    }

    private let canvas: MapCanvas
    private let count: Int
    private var editor: EditorSession { canvas.editor }
    private var input: Movement?
    private var delivered = [Double]()
    private var durations = [Double]()
    private var sent = 0
    private var events = 0
    private var settled = false
    private var zooming = false
    private var firstTick = 0.0
    private var previousTick = 0.0
    private let cycles = 180

    private init(canvas: MapCanvas, count: Int) {
        self.canvas = canvas
        self.count = count
        super.init()
    }

    static func run(_ model: DisplayModel) async throws {
        let panel = NSPanel(
            contentRect: CGRect(x: 0, y: 0, width: 1240, height: 760),
            styleMask: [.titled, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isRestorable = false
        panel.title = "PetaMinda · Measuring map navigation"
        panel.center()
        defer { panel.contentView = nil; panel.close() }
        emit("live,ideas,mode,events,draws,ticks_per_second,draws_per_second,latency_p50_ms,latency_p95_ms,max_ms")
        for size in [100, 1_000, 10_000] {
            var file = sample(size, model: model)
            try recordModel(file, expected: model, count: size)
            try file.map.arrange(measuring: MapScene.measuredLabels(file.map))
            let doc = MapDocument(file)
            let sizeInPoints = CGSize(width: 1240, height: 760)
            let host = NSHostingView(
                rootView: ContentView(document: doc)
                    .frame(width: sizeInPoints.width, height: sizeInPoints.height))
            host.sizingOptions = []
            host.frame = CGRect(origin: .zero, size: sizeInPoints)
            let start = CACurrentMediaTime()
            panel.contentView = host
            panel.setContentSize(sizeInPoints)
            host.layoutSubtreeIfNeeded()
            panel.orderFront(nil)
            let cutoff = start + 15
            while (findCanvas(host)?.editor.viewport.height ?? 0) < 600 && CACurrentMediaTime() < cutoff {
                try await Task.sleep(for: .milliseconds(8))
            }
            let canvas = try #require(findCanvas(host))
            try #require(canvas.editor.scene?.regions.count == size)
            let elapsed = String(format: "%.2f", (CACurrentMediaTime() - start) * 1000)
            canvas.editor.columns = .detailOnly
            canvas.editor.inspector = false
            // SwiftUI may still be animating the initial outline collapse.
            let layoutDeadline = CACurrentMediaTime() + 3
            while canvas.bounds.width < sizeInPoints.width - 1 && CACurrentMediaTime() < layoutDeadline {
                try await Task.sleep(for: .milliseconds(16))
            }
            let bounds = canvas.bounds
            // The title bar can gain a toolbar once the document appears.
            emit("host,\(size),\(host.bounds.width),\(host.bounds.height),\(bounds.width),\(bounds.height)")
            try #require(abs(bounds.width - sizeInPoints.width) <= 1)
            try #require(abs(bounds.height - sizeInPoints.height) <= 1)
            let current = try #require(panel.screen)
            emit(
                "window,\(size),\(Int(bounds.width)),\(Int(bounds.height)),\(panel.backingScaleFactor),\(current.maximumFramesPerSecond),\(elapsed)"
            )
            try await LiveWindow(canvas: canvas, count: size).measure(window: panel)
            panel.contentView = nil
        }
    }

    private static func findCanvas(_ parent: NSView) -> MapCanvas? {
        if let canvas = parent as? MapCanvas { return canvas }
        for view in parent.subviews {
            if let canvas = findCanvas(view) { return canvas }
        }
        return nil
    }

    private func measure(window: NSWindow) async throws {
        canvas.recordedFrame = { [weak self] camera, id in
            guard let self, let input, input.revision == id, input.camera == camera else { return }
            let now = CACurrentMediaTime()
            durations.append(1000 * (now - input.time))
            delivered.append(now)
            self.input = nil
        }
        defer { canvas.recordedFrame = nil }
        if count == 1000 {
            for mode in ["fitPan", "fitZoom", "actualPan", "actualZoom"] {
                editor.fit()
                if mode.hasPrefix("actual") { editor.zoom(1 / editor.camera.scale) }
                zooming = mode.hasSuffix("Zoom")
                try await Task.sleep(for: .milliseconds(400))
                try await navigate(mode, in: window)
            }
            editor.overview = true
            editor.fit()
            zooming = false
            try #require(!editor.overviewFrame.isNull)
            try await Task.sleep(for: .milliseconds(600))
            try await navigate("overviewPan", in: window)
            editor.overview = false
        }
        editor.fit()
        editor.zoom(1 / editor.camera.scale)
        editor.select(String(count - 1), reveal: true)
        let undo = UndoManager()
        undo.groupsByEvent = false
        editor.undo = undo
        defer { undo.removeAllActions() }
        try await Task.sleep(for: .milliseconds(300))
        reset()
        firstTick = CACurrentMediaTime()
        for i in 1...30 {
            let before = CACurrentMediaTime()
            undo.beginUndoGrouping()
            editor.rename()
            editor.commit("Harbor \(i)")
            undo.endUndoGrouping()
            try #require(editor.current?.title == "Harbor \(i)")
            try record(before)
            while input != nil && CACurrentMediaTime() - before < 3 {
                try await Task.sleep(for: .milliseconds(2))
            }
            try #require(input == nil)
            try await Task.sleep(for: .milliseconds(15))
        }
        try report("rename")
    }

    private func navigate(_ name: String, in window: NSWindow) async throws {
        reset()
        let link = window.displayLink(target: self, selector: #selector(step(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        defer { link.invalidate() }
        let stop = CACurrentMediaTime() + 15
        link.add(to: .main, forMode: .common)
        while !settled && CACurrentMediaTime() < stop {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(settled, "Keep the benchmark window visible on an active screen")
        try report(name)
    }

    @objc private func step(_ link: CADisplayLink) {
        if sent >= cycles {
            if input == nil { settled = true }
            return
        }
        let now = CACurrentMediaTime()
        if events == 0 { firstTick = now }
        events += 1
        previousTick = now
        let direction = sent % 60 < 30
        if zooming {
            editor.zoom(direction ? 1.012 : 1 / 1.012, around: canvas.bounds.center)
        } else {
            editor.pan(CGSize(width: direction ? 2 : -2, height: direction ? -1 : 1))
        }
        do { try record(now) } catch { settled = true }
    }

    private func reset() {
        input = nil
        sent = 0
        events = 0
        firstTick = 0
        previousTick = 0
        durations = []
        delivered = []
        settled = false
    }

    private func record(_ start: Double) throws {
        let scene = try #require(editor.scene)
        sent += 1
        input = Movement(time: start, camera: editor.camera, revision: scene.revision)
    }

    private func report(_ name: String) throws {
        try #require(!delivered.isEmpty)
        let sorted = durations.sorted()
        func value(_ fraction: Double) -> Double {
            sorted[Int(ceil(Double(sorted.count) * fraction)) - 1]
        }
        let tickRate = events > 1 ? Double(events - 1) / (previousTick - firstTick) : 0
        let paintRate = Double(delivered.count - 1) / max(0.001, delivered.last! - delivered.first!)
        let totals = [tickRate, paintRate, value(0.5), value(0.95), value(1)]
        let row = totals.map { String(format: "%.3f", $0) }.joined(separator: ",")
        emit("live,\(count),\(name),\(sent),\(delivered.count),\(row)")
    }
}
