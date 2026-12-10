import SwiftUI

private final class PanelPlacement: ObservableObject {
    @Published var isPresented = false
    @Published var arrowX: CGFloat = 325
    @Published var maxContentHeight: CGFloat = 600
}

private final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class MenuPanelHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct PanelViewport<Content: View>: View {
    @ObservedObject var placement: PanelPlacement
    let resize: (CGSize) -> Void
    @ViewBuilder let content: (Bool) -> Content
    @State private var idealSize = CGSize(width: 650, height: 300)

    var body: some View {
        // AppKit sizes the viewport. A second frame from SwiftUI can move the
        // scroll content briefly before the anchored window catches up.
        ScrollView {
            content(placement.isPresented)
                .fixedSize(horizontal: true, vertical: true)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                    guard size.width > 0, size.height > 0, idealSize != size else { return }
                    DispatchQueue.main.async {
                        idealSize = size
                        resizeWindow(for: size)
                    }
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.never)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(PulsePanelSurface(arrowX: placement.arrowX))
        .onChange(of: placement.maxContentHeight) { _, _ in
            DispatchQueue.main.async { resizeWindow(for: idealSize) }
        }
    }

    private func resizeWindow(for contentSize: CGSize) {
        resize(CGSize(width: contentSize.width,
                      height: min(contentSize.height, placement.maxContentHeight) + PulsePanelOutline.arrowHeight))
    }
}

@MainActor
final class PulseDelegate: NSObject, NSApplicationDelegate {
    private let tileEditor = TileEditor()
    private let updater = AppUpdater()
    private var statusItem: NSStatusItem?
    private var panel: MenuPanel?
    private let placement = PanelPlacement()
    private var panelSize = CGSize(width: 650, height: 300 + PulsePanelOutline.arrowHeight)
    private var outsideClickMonitor: Any?
    private var localClickMonitor: Any?
    private var desktopSessionMonitor: Task<Void, Never>?

    private var previewWindow: NSWindow?

    /// Layout check without the menu bar: AI_PULSE_PREVIEW=<png path> renders the panel with
    /// fixture data (2 Claude + 3 Codex + 3 Antigravity) into a PNG and exits.
    @MainActor private func runPreview(_ path: String) {
        let store = PulseStore.shared
        let env = ProcessInfo.processInfo.environment
        store.loadPreviewFixtures(limit: env["AI_PULSE_PREVIEW_CARD_COUNT"].flatMap(Int.init))
        let dark = env["AI_PULSE_PREVIEW_DARK"] != nil
        let editor = TileEditor(storage: nil)
        if env["AI_PULSE_PREVIEW_EDIT"] != nil {
            editor.begin(accountCardSlots(accountCards(from: store.cards)).map { $0?.layoutKey })
        }
        editor.suggestedStack(accountCardSlots(accountCards(from: store.cards)))
        let host = NSHostingView(rootView: PulsePanel(store: store, editor: editor, updater: updater)
            .modifier(PulsePanelSurface()))
        let size = host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        previewWindow = window
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            host.layoutSubtreeIfNeeded()
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
            exit(0)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let path = ProcessInfo.processInfo.environment["AI_PULSE_PREVIEW"] { runPreview(path); return }
        installStatusItem()
        PulseStore.shared.start()
        updater.restoreInstallMessage()
        Task { await updater.checkIfDue() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        tileEditor.finish()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let button = statusItem?.button, panel?.isVisible == false {
            togglePanel(button)
        }
        return false
    }

    @MainActor private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "AI Pulse" // Preserve the saved menu bar position and visibility.
        item.button?.image = SigmariumBrand.menuBarImage()
        item.button?.toolTip = SigmariumBrand.displayName
        item.button?.target = self
        item.button?.action = #selector(togglePanel(_:))
        item.isVisible = true
        let content = PanelViewport(placement: placement, resize: { [weak self] size in
            self?.panelSize = size
            self?.positionPanel()
        }) { [tileEditor, updater, weak self] presented in
            PulsePanel(store: .shared, editor: tileEditor, updater: updater, isPresented: presented) {
                self?.closePanel()
            }
        }
        let panel = MenuPanel(contentRect: NSRect(origin: .zero, size: panelSize),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = SigmariumBrand.displayName
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.acceptsMouseMovedEvents = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let host = MenuPanelHost(rootView: content)
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel
        statusItem = item
    }

    @MainActor @objc private func togglePanel(_ sender: NSStatusBarButton) {
        guard let panel, let window = sender.window, let screen = window.screen else { return }
        if panel.isVisible {
            closePanel()
            return
        }
        let top = min(window.frame.minY, screen.visibleFrame.maxY)
        placement.maxContentHeight = max(1, top - screen.visibleFrame.minY - PulsePanelOutline.arrowHeight - 6)
        placement.isPresented = true
        panel.contentView?.layoutSubtreeIfNeeded()
        positionPanel()
        panel.makeKeyAndOrderFront(sender)
        sender.highlight(true)
        panelDidShow()
    }

    private func positionPanel() {
        guard let panel, let button = statusItem?.button, let menuWindow = button.window,
              let screen = menuWindow.screen else { return }
        let visibleFrame = screen.visibleFrame
        let anchorX = menuWindow.convertToScreen(button.convert(button.bounds, to: nil)).midX
        let left = max(visibleFrame.minX + 4, min(anchorX - panelSize.width / 2,
                                                visibleFrame.maxX - panelSize.width - 4))
        let top = min(menuWindow.frame.minY, visibleFrame.maxY)
        let arrowX = anchorX - left
        if placement.arrowX != arrowX { placement.arrowX = arrowX }
        let frame = NSRect(x: left, y: top - panelSize.height, width: panelSize.width, height: panelSize.height)
        if panel.frame != frame {
            panel.setFrame(frame, display: panel.isVisible, animate: false)
            panel.invalidateShadow()
        }
    }

    private func panelDidShow() {
        Task { await updater.checkIfDue() }
        desktopSessionMonitor?.cancel()
        PulseStore.shared.clearAntigravityDesktop()
        desktopSessionMonitor = Task {
            while !Task.isCancelled {
                await PulseStore.shared.refreshAntigravityDesktop()
                do { try await Task.sleep(for: .seconds(10)) } catch { break }
            }
        }
        stopClickMonitors()
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            let point = NSEvent.mouseLocation
            Task { @MainActor in
                self?.closeIfOutside(window: nil, point: point)
            }
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
            self?.closeIfOutside(window: event.window, point: point)
            return event
        }
    }

    private func closeIfOutside(window eventWindow: NSWindow?, point: NSPoint) {
        if eventWindow is NSOpenPanel || eventWindow is NSColorPanel { return }
        guard let window = panel,
              !statusButtonContains(point), !window.frame.contains(point) else { return }
        // A SwiftUI popover such as the health details can extend past the panel.
        var parent = eventWindow
        while let attached = parent {
            if attached === window { return }
            parent = attached.parent
        }
        closePanel()
    }

    @MainActor private func statusButtonContains(_ point: NSPoint) -> Bool {
        guard let button = statusItem?.button, let window = button.window else { return false }
        return window.convertToScreen(button.convert(button.bounds, to: nil)).contains(point)
    }

    private func closePanel() {
        placement.isPresented = false
        panel?.orderOut(nil)
        statusItem?.button?.highlight(false)
        tileEditor.finish()
        desktopSessionMonitor?.cancel()
        desktopSessionMonitor = nil
        PulseStore.shared.clearAntigravityDesktop()
        stopClickMonitors()
    }

    @MainActor private func stopClickMonitors() {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
        outsideClickMonitor = nil
        localClickMonitor = nil
    }


}

@main
struct PulseApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = PulseDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
