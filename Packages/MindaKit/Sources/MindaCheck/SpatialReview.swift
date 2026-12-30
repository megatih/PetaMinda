import CoreGraphics
import Darwin
import Foundation
import MindaCore
import MindaGeometry
import MindaRender

func verifySpatial(_ file: MapFile, proposal: SlideDeck, visible: [IdeaID], output: URL, name: String) throws {
    var deck = proposal
    deck.settings.mode = .spatial
    deck.settings.sky = .lagoon
    let show = try SlideScene(file, deck: deck)
    guard let scene = show.spatial, Set(scene.layout.slots.keys) == Set(visible) else {
        throw CheckFailure("Incomplete 3D view")
    }
    if let reason = scene.fallbackReason { print("Using reduced graphics. \(reason)") }
    let folder = output.appending(path: "space")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let size = CGSize(width: 960, height: 540)
    let lens = try scene.layout.fitted(size: size)
    guard !scene.project(lens).labels.isEmpty,
        scene.layout.nodes.allSatisfy({ node in
            guard let point = lens.project(node.center) else { return false }
            return CGRect(origin: .zero, size: size).contains(point.point)
        })
    else { throw CheckFailure("Clipped 3D overview") }
    try MapImage.encode(scene.image(lens: lens)).write(to: folder.appending(path: name), options: .atomic)
    try show.png(index: deck.slides.count - 1, size: size).write(
        to: folder.appending(path: "detail-" + name), options: .atomic)
}

/// A reproducible load with five branches per parent, no external resources
/// and sequential view changes. Record the offscreen round trip separately
/// from CPU projection. Live Metal draws do not synchronously read pixels.
private func spatialLoad(_ count: Int) throws -> MapFile {
    var map = MindMap(title: "Routes", id: "0")
    map.ideas[0].spatial.object = .compass
    let colors = map.theme.palette
    for n in 1..<count {
        let k = Double(n)
        let radius = sqrt(k) * 78
        let angle = k * 2.399963229728653
        var idea = Idea(
            id: String(n), parent: String((n - 1) / 5), title: "Path \(n)",
            position: CGPoint(x: radius * cos(angle), y: radius * sin(angle)))
        idea.style.ink = colors[n % colors.count]
        map.ideas.append(idea)
    }
    return MapFile(map: map)
}

func spatialBench() throws {
    print(
        "ideas,zoom,triangles,buffer_MiB,peak_RSS_MiB,build_ms,labels,project_p50_ms,project_p95_ms,frame_p50_ms,frame_p95_ms"
    )
    try autoreleasepool {
        let warm = try SpaceScene(spatialLoad(10))
        _ = try warm.image(lens: warm.layout.fitted(size: CGSize(width: 320, height: 180)))
    }
    for count in [100, 1000, 10000] {
        try autoreleasepool {
            let file = try spatialLoad(count)
            let size = CGSize(width: 1280, height: 800)
            let start = ProcessInfo.processInfo.systemUptime
            let scene = try SpaceScene(file)
            guard let renderer = scene.surface else {
                throw CheckFailure(scene.fallbackReason ?? "Metal unavailable")
            }
            let view = try scene.layout.fitted(size: size)
            let build = (ProcessInfo.processInfo.systemUptime - start) * 1000
            for zoom: Float in [1, 4] {
                var cpu = [Double](), render = [Double]()
                var labels = 0
                for n in -4..<60 {
                    try autoreleasepool {
                        let lens = try Perspective(
                            orbit: view.orbit.zoomed(by: zoom).turned(yaw: Float(n) * 0.9, elevation: 0),
                            size: size)
                        let before = ProcessInfo.processInfo.systemUptime
                        let layout = scene.project(lens)
                        let split = ProcessInfo.processInfo.systemUptime
                        let image = try scene.image(lens: lens)
                        let finish = ProcessInfo.processInfo.systemUptime
                        guard image.width == 1280 else { throw MapError.invalidFile }
                        if n >= 0 {
                            labels = max(labels, layout.labels.count)
                            cpu.append((split - before) * 1000)
                            render.append((finish - split) * 1000)
                        }
                    }
                }
                var memory = rusage()
                guard getrusage(RUSAGE_SELF, &memory) == 0 else {
                    throw CheckFailure("Process memory unavailable")
                }
                func report(_ values: [Double]) -> String {
                    let times = values.sorted()
                    return String(format: "%.3f,%.3f", times[29], times[56])
                }
                let bytes = String(
                    format: "%.1f,%.1f,%.2f", Double(renderer.bufferBytes) / 1048576,
                    Double(memory.ru_maxrss) / 1048576, build)
                print(
                    "\(count),\(Int(zoom)),\(renderer.triangleCount),\(bytes),\(labels),\(report(cpu)),\(report(render))"
                )
            }
        }
    }
}
