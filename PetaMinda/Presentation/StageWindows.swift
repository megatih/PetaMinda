import AppKit
import MindaCore
import MindaRender
import SwiftUI

extension EditorSession {
    func play(_ mode: PlaybackMode = .manual, fromStart: Bool = false, presenter: Bool = false) {
        guard draft == nil, spaces.displayed.contains(.presentation), contentTool == nil else { return }
        guard let scene = presentation.scene else {
            issue = presentation.error ?? PresentationError.empty.localizedDescription; return
        }
        activate(.presentation)
        presentation.takeFocus()
        let session = StageWindows(
            scene: scene, mode: mode, presenter: presenter,
            window: presentation.surface?.window ?? NSApp.keyWindow,
            audience: presentation.displayID)
        presentation.stage = session
        session.onEnd = { [weak self, weak session] in
            guard let self, presentation.stage === session else { return }
            presentation.stage = nil
            presentation.takeFocus()
        }
        session.begin(at: fromStart ? 0 : presentation.index)
    }
}

/// Receive keys only while one of this presentation's windows is active.
/// Normal app switching, system commands and text field editing remain available.
private final class StageWindow: NSWindow {
    weak var session: StageWindows?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, session?.handle(event, editing: firstResponder is NSTextView) == true { return }
        super.sendEvent(event)
    }
    override func cancelOperation(_ sender: Any?) { session?.end() }
    override func performClose(_ sender: Any?) { session?.end() }
}

@Observable final class StageWindows: NSObject, NSWindowDelegate {
    @ObservationIgnored private static weak var active: StageWindows?
    @ObservationIgnored private weak var origin: NSWindow?
    @ObservationIgnored private var projection: StageWindow?
    @ObservationIgnored private var control: StageWindow?
    @ObservationIgnored private var priorOptions: NSApplication.PresentationOptions?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private var numberTime: Double = 0
    @ObservationIgnored var onEnd: (() -> Void)?
    let player: StagePlayer
    private(set) var route: DisplayRoute
    private(set) var number = ""
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var reduce: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    init(scene: SlideScene, mode: PlaybackMode, presenter: Bool, window: NSWindow?, audience: UInt32? = nil) {
        origin = window
        player = StagePlayer(scene: scene, mode: mode)
        let primary = window?.screen?.displayNumber ?? NSScreen.main?.displayNumber ?? 0
        var plan = DisplayRoute(
            main: primary, available: NSScreen.screens.map(\.displayNumber), presenting: presenter)
        if let audience { plan.project(on: audience) }
        route = plan
        super.init()
    }
    func begin(at index: Int) {
        guard !isOpen else { return }
        Self.active?.end()
        Self.active = self
        isOpen = true
        priorOptions = NSApp.presentationOptions
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(displaysChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
        center.addObserver(
            self, selector: #selector(loseFocus), name: NSApplication.willResignActiveNotification, object: NSApp)
        if let origin {
            center.addObserver(
                self, selector: #selector(originClosing), name: NSWindow.willCloseNotification, object: origin)
        }
        player.start(at: now, index: index)
        position()
        if isOpen { schedule() }
    }

    @objc private func displaysChanged(_ notification: Notification) {
        guard isOpen else { return }
        let primary = origin?.screen?.displayNumber ?? NSScreen.main?.displayNumber ?? 0
        route.update(main: primary, available: NSScreen.screens.map(\.displayNumber))
        position()
    }
    @objc private func loseFocus(_ notification: Notification) {
        if isOpen, player.running, player.mode != .kiosk { toggle() }
    }
    @objc private func originClosing(_ notification: Notification) { end() }
    func windowShouldClose(_ sender: NSWindow) -> Bool { end(); return false }

    private func close(_ window: StageWindow?) {
        window?.delegate = nil
        window?.session = nil
        window?.orderOut(nil)
        window?.contentView = nil
        window?.close()
    }

    private func build(_ screen: NSScreen, presenter: Bool) -> StageWindow {
        let window = StageWindow(
            contentRect: screen.frame,
            styleMask: presenter ? [.titled, .closable, .resizable] : [.borderless],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.animationBehavior = .none
        window.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        window.hidesOnDeactivate = true
        window.session = self
        window.delegate = self
        window.backgroundColor = presenter ? .windowBackgroundColor : .black
        window.title = presenter ? "Presenter Display" : "Audience"
        window.setAccessibilityLabel(window.title)
        window.setAccessibilityIdentifier(presenter ? "presenter-window" : "audience-window")
        if presenter {
            let root = NSHostingView(rootView: PresenterView(session: self, player: player))
            root.sizingOptions = []
            window.contentView = root
            window.contentMinSize = CGSize(width: 592, height: 392)
        } else {
            window.hasShadow = false
            let root = NSHostingView(rootView: AudienceView(session: self, player: player))
            root.sizingOptions = []
            window.contentView = root
        }
        return window
    }
    private func position() {
        guard isOpen else { return }
        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.displayNumber == route.audience }) else { end(); return }
        let second = screens.first { $0.displayNumber == route.speaker }
        // Hide the presenter before any audience surface changes displays.
        control?.orderOut(nil)
        if route.rehearsal {
            close(projection)
            projection = nil
            restoreBars()
        } else {
            if priorOptions?.isEmpty == true, NSApp.presentationOptions.isEmpty {
                NSApp.presentationOptions = [.autoHideDock, .autoHideMenuBar]
            }
            let audience = projection ?? build(screen, presenter: false)
            projection = audience
            audience.setFrame(screen.frame, display: true)
            audience.makeKeyAndOrderFront(nil)
        }
        if route.presenting {
            let target = second ?? screen
            let console = control ?? build(target, presenter: true)
            control = console
            let available = target.visibleFrame.insetBy(dx: 12, dy: 12)
            let size = CGSize(width: min(1152, available.width), height: min(758, available.height))
            let frame = CGRect(
                x: available.midX - size.width / 2, y: available.midY - size.height / 2, width: size.width,
                height: size.height)
            console.setFrame(frame.integral, display: true)
            console.makeKeyAndOrderFront(nil)
        } else {
            close(control)
            control = nil
        }
    }
    func swap() { route.swap(); position() }
    func togglePresenter() { route.togglePresenter(); position() }
    func project(on id: UInt32) { route.project(on: id); position() }
    private func restoreBars() {
        if let priorOptions, priorOptions.isEmpty, NSApp.presentationOptions == [.autoHideDock, .autoHideMenuBar] {
            NSApp.presentationOptions = priorOptions
        }
    }
    func end() {
        guard isOpen else { return }
        isOpen = false
        NotificationCenter.default.removeObserver(self)
        loop?.cancel()
        loop = nil
        close(control)
        control = nil
        close(projection)
        projection = nil
        player.stop()
        restoreBars()
        if Self.active === self { Self.active = nil }
        if origin?.isVisible == true { origin?.makeKeyAndOrderFront(nil) }
        onEnd?()
        onEnd = nil
    }

    private func schedule() {
        loop?.cancel()
        guard isOpen, player.running else { return }
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled, let delay = self?.tick() {
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            }
        }
    }
    private func tick() -> Double? {
        guard isOpen, player.running else { return nil }
        let sample = now
        if !number.isEmpty, sample - numberTime > 3 { number = "" }
        player.refresh(at: sample, reducedMotion: reduce)
        return player.running ? player.suggestedInterval : nil
    }
    func toggle() { player.toggle(at: now); schedule() }
    func pauseForCue() { player.pauseForCue(at: now); schedule() }
    func toggleMute() { player.setMuted(!player.muted, at: now); schedule() }
    func jump(_ index: Int) { number = ""; player.jump(index, at: now); schedule() }
    func step(_ by: Int) {
        number = ""
        if by == 1, player.next == nil { end(); return }
        player.step(by, at: now, reducedMotion: reduce)
        schedule()
    }
    func handle(_ event: NSEvent, editing: Bool) -> Bool {
        guard isOpen else { return false }
        if event.keyCode == 53 { end(); return true }
        if editing || !event.modifierFlags.intersection([.control, .command, .option]).isEmpty { return false }
        let text = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch event.keyCode {
        case 123, 126, 116, 51: step(-1)
        case 124, 125, 121: step(1)
        case 115: jump(0)
        case 119: jump(player.count - 1)
        case 36, 76:
            if let n = Int(number), now - numberTime <= 3 { jump(n - 1) } else { step(1) }
        case 49: if player.mode == .manual { step(1) } else { toggle() }
        default:
            switch text {
            case "p": togglePresenter()
            case "x": if route.speaker != nil { swap() }
            case "m": toggleMute()
            case "b", ".": player.blank.toggle()
            case "o": player.showOutline.toggle()
            case "s": toggle()
            default:
                if text.count == 1, Int(text) != nil {
                    let time = now
                    if time - numberTime > 3 || number.count > 6 { number = "" }
                    number += text
                    numberTime = time
                } else {
                    return false
                }
            }
        }
        return true
    }
}
