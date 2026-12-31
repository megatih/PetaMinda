import AppKit
import MindaCore
import MindaGeometry
import MindaRender
import SwiftUI

struct ScheduleBridge: NSViewRepresentable {
    let editor: EditorSession
    let pane: SchedulePane
    func makeNSView(context: Context) -> ScheduleBoard { ScheduleBoard(editor: editor, pane: pane) }
    func updateNSView(_ view: ScheduleBoard, context: Context) { view.refresh() }
}

/// Both scroll views use the same row origin. Keep the time ruler pinned
/// horizontally to the chart and vertically to the native table header.
final class ScheduleBoard: NSSplitView, ScheduleSurfaceOwner {
    // NSSplitView consults its delegate during sidebar action lookup.
    // Using the split view itself as delegate recurses on menu validation.
    private let coordinator = ScheduleDivider()
    let editor: EditorSession
    let pane: SchedulePane
    let table: ProjectTable
    let chart: ScheduleChart
    private let ruler: ScheduleRuler
    private let list = NSScrollView()
    private let plot = NSScrollView()
    private let right = FlippedContainer()
    private var syncing = false
    private var lastWidth: CGFloat = -1
    private var previousScale: CGFloat = 1
    private var previousSelection: IdeaID?
    private var pending: IdeaID?
    private var measuring = false
    // On recent macOS the floating header covers the first part of the
    // clip view. Its topmost scroll position is negative by that inset.
    private var headerHeight: CGFloat { max(list.contentView.frame.minY, table.headerView?.frame.height ?? 0) }
    private var overlap: CGFloat { max(0, headerHeight - list.contentView.frame.minY) }
    private var chartVisible: Bool { pane.mode == .time || pane.showChart }

    init(editor: EditorSession, pane: SchedulePane) {
        self.editor = editor
        self.pane = pane
        chart = ScheduleChart(editor: editor, pane: pane)
        ruler = ScheduleRuler(frame: .zero)
        table = ProjectTable(editor: editor, pane: pane)
        super.init(frame: CGRect(x: 0, y: 0, width: 780, height: 380))
        pane.surface = self
        delegate = coordinator
        dividerStyle = .thin
        isVertical = true
        clipsToBounds = true
        for scroll in [list, plot] {
            scroll.hasHorizontalScroller = true
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.automaticallyAdjustsContentInsets = false
            scroll.verticalScrollElasticity = .none
            scroll.contentView.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(scrolled(_:)),
                name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        }
        list.documentView = table
        plot.documentView = chart
        if pane.mode == .gantt {
            list.frame = CGRect(x: 0, y: 0, width: 365, height: 380)
            addArrangedSubview(list)
        }
        right.addSubview(ruler)
        right.addSubview(plot)
        ruler.setAccessibilityElement(false)
        if chartVisible { addArrangedSubview(right) }
        adjustSubviews()
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        pane.surface = self
        Task { @MainActor [weak self] in
            guard let self, let window, pane.surface === self, editor.activeSchedule === pane, editor.draft == nil,
                !(window.firstResponder is NSTextView)
            else { return }
            // An accessibility action or click may already have picked a
            // control while the split view was completing its first layout.
            if let focused = window.firstResponder as? NSView, focused.isDescendant(of: self) { return }
            takeFocus()
        }
    }
    func takeFocus() {
        if chartVisible && window?.firstResponder === chart { return }
        if chartVisible && (pane.mode == .time || pane.linking != nil) {
            window?.makeFirstResponder(chart)
        } else {
            window?.makeFirstResponder(table)
        }
    }
    func reveal(_ id: IdeaID) {
        pending = id
        needsLayout = true
    }

    func refresh() {
        syncing = true
        if chartVisible != (right.superview != nil) {
            if chartVisible { addArrangedSubview(right) } else { right.removeFromSuperview() }
            adjustSubviews()
            lastWidth = -1
        }
        if pane.mode == .gantt {
            if table.numberOfColumns != pane.columns.count { lastWidth = -1 }
            table.refresh(
                scene: pane.scene, columns: pane.columns, selection: editor.selection,
                revision: editor.document.revision)
        }
        let chosen = editor.primary
        if chosen != previousSelection || previousScale != pane.scale { pending = chosen }
        previousScale = pane.scale
        previousSelection = chosen
        ruler.scene = pane.scene
        chart.refresh(scene: pane.scene, selection: Set(editor.selection), connecting: pane.linking != nil)
        syncing = false
        needsLayout = true
    }

    fileprivate func tableWidth(_ value: CGFloat) -> CGFloat {
        guard chartVisible else { return bounds.width }
        let canFit = max(0, bounds.width - dividerThickness)
        return max(min(155, canFit * 0.52), min(canFit - min(138, canFit * 0.48), value))
    }
    private var preferredWidth: CGFloat {
        if let width = pane.preferredTableWidth { return width }
        // Start on a column boundary where space permits. The user can
        // still drag the divider or scroll sideways to see every field.
        // At the standard window width keep the dates together. Leaving
        // forty percent for the chart fits the complete five-column list.
        let limit = bounds.width * 0.60
        var next: CGFloat = 0
        for index in table.tableColumns.indices {
            // NSTableView includes its own margins and spacing in this rect.
            // Summing preferred widths can leave part of the next date showing.
            let edge = table.rect(ofColumn: index).maxX
            if edge > limit { break }
            next = edge
        }
        return next > 0 ? next + 2 : bounds.width * 0.49
    }

    fileprivate func positionPanes() {
        if pane.mode == .time {
            right.frame = bounds
        } else {
            let desired = preferredWidth
            let width = tableWidth(desired).rounded()
            list.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
            let offset = width + dividerThickness
            right.frame = CGRect(x: offset, y: 0, width: max(0, bounds.width - offset), height: bounds.height)
        }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0, !measuring else { return }
        measuring = true
        defer { measuring = false }
        if lastWidth != bounds.width {
            lastWidth = bounds.width
            positionPanes()
        }
        let showingTable = pane.mode == .gantt
        if showingTable { list.layoutSubtreeIfNeeded() }
        if chartVisible {
            let height = showingTable ? headerHeight : ScheduleScene.headerHeight
            let origin = list.contentView.bounds.minY + overlap
            ruler.frame = CGRect(x: 0, y: 0, width: right.bounds.width, height: height)
            plot.frame = CGRect(
                x: 0, y: height, width: right.bounds.width, height: max(0, right.bounds.height - height))
            plot.layoutSubtreeIfNeeded()
            let width = plot.contentSize.width.rounded(.down)
            if width > 0 && pane.viewport != max(120, width) {
                Task { @MainActor [weak self] in
                    guard let self, chartVisible, plot.contentSize.width.rounded(.down) == width else { return }
                    pane.resize(width)
                }
            }
            let size = pane.scene?.layout.bounds.size ?? .zero
            let next = CGSize(width: max(size.width, width), height: max(size.height, plot.contentSize.height))
            if chart.frame.size != next { chart.setFrameSize(next) }
            if showingTable { match(plot, y: origin) }
            followRuler()
        }
        if let id = pending, let scene = pane.scene {
            pending = nil
            if showingTable, let row = scene.rowPositions[id], row < table.numberOfRows {
                table.scrollRowToVisible(row)
            }
            if chartVisible {
                var target = scene.layout.bars[id]?.pickFrame ?? scene.layout.lanes.first { $0.id == id }?.heading
                if var area = target {
                    let content = chart.visibleRect
                    if area.width > content.width { area.size.width = max(1, content.width - 10) }
                    target = area.insetBy(dx: -5, dy: -6).intersection(chart.bounds)
                    if let target, !target.isNull { chart.scrollToVisible(target) }
                }
            }
        }
    }

    @objc private func scrolled(_ note: Notification) {
        guard !syncing, let source = note.object as? NSClipView else { return }
        syncing = true
        defer { syncing = false }
        if pane.mode == .gantt && chartVisible {
            if source === list.contentView {
                match(plot, y: source.bounds.minY + overlap)
            } else {
                match(list, y: source.bounds.minY - overlap)
            }
        }
        followRuler()
    }
    private func followRuler() {
        let x = plot.contentView.bounds.minX
        if ruler.bounds.minX != x { ruler.setBoundsOrigin(CGPoint(x: x, y: 0)); ruler.needsDisplay = true }
        if pane.mode == .time { chart.needsDisplay = true }
    }
    private func match(_ scroll: NSScrollView, y: CGFloat) {
        let clip = scroll.contentView
        guard abs(clip.bounds.minY - y) > 0.1 else { return }
        var next = clip.bounds
        next.origin.y = y
        clip.scroll(to: clip.constrainBoundsRect(next).origin)
        scroll.reflectScrolledClipView(clip)
    }
}

private final class ScheduleDivider: NSObject, NSSplitViewDelegate {
    func splitView(
        _ splitView: NSSplitView, constrainSplitPosition proposedPosition: CGFloat, ofSubviewAt dividerIndex: Int
    ) -> CGFloat {
        guard let board = splitView as? ScheduleBoard else { return proposedPosition }
        let next = board.tableWidth(proposedPosition)
        board.pane.preferredTableWidth = next
        return next
    }
    func splitView(_ splitView: NSSplitView, canCollapseSubview subview: NSView) -> Bool { false }
    func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize) {
        (splitView as? ScheduleBoard)?.positionPanes()
    }
}

private final class FlippedContainer: NSView {
    override var isFlipped: Bool { true }
}

private final class ScheduleRuler: NSView {
    var scene: ScheduleScene? { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        scene?.drawHeader(
            in: cg, height: bounds.height, dark: dark,
            contrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast)
    }
}
