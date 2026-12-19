import AppKit
import OSLog
import SwiftUI
#if SWIFT_PACKAGE
import CodexMenuCore
#endif

private let refreshIntervalKey = "codexRefreshSeconds"

struct LimitCard: View {
    @ObservedObject var usage: Usage
    private static let codexIcon: NSImage? = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = ["/Applications/Codex.app", "\(home)/Applications/Codex.app"]
            .first { FileManager.default.fileExists(atPath: $0) }
        return path.map { NSWorkspace.shared.icon(forFile: $0) }
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let icon = Self.codexIcon {
                    Image(nsImage: icon).resizable().interpolation(.high).frame(width: 20, height: 20)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .foregroundStyle(.purple).accessibilityHidden(true)
                }
                Text("Codex").font(.headline)
                Spacer()
                if usage.limits.any || usage.hasError {
                    Circle().fill(usage.hasError ? Color.red : Color.green).frame(width: 7, height: 7)
                        .accessibilityLabel(usage.hasError ? L10n.text("offline") : L10n.text("online"))
                }
            }
            if let issue = usage.issue {
                Text(issue.message).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(usage.limits.windows.enumerated()), id: \.offset) { _, window in
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(window.cardTitle).font(.subheadline.weight(.medium))
                        Spacer()
                        Text("\(window.remaining)%")
                            .font(.system(size: 23, weight: .semibold, design: .rounded)).monospacedDigit()
                    }
                    GeometryReader { area in
                        Capsule().fill(Color.purple.opacity(0.16)).overlay(alignment: .leading) {
                            Capsule().fill(Color.purple.gradient)
                                .frame(width: area.size.width * Double(window.remaining) / 100)
                        }
                    }.frame(height: 5).accessibilityHidden(true)
                    if let date = window.reset {
                        Text(L10n.format("reset", date.formatted(date: .abbreviated, time: .shortened)))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if let resets = usage.resets {
                Divider()
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(L10n.text("resets")).font(.subheadline.weight(.medium))
                        Spacer()
                        Text("\(resets.availableCount)").font(.subheadline.monospacedDigit().weight(.semibold))
                    }
                    if resets.availableCount > 0 {
                        let groups = resets.expirationGroups
                        ForEach(groups, id: \.day) { group in
                            Text(L10n.format("expiry", group.count, group.day.formatted(date: .abbreviated, time: .omitted)))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        let unknown = resets.availableCount - groups.reduce(0) { $0 + $1.count }
                        if unknown > 0 {
                            Text(L10n.format("unknown_expiry", unknown)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(15)
        .frame(width: 272)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
        .overlay {
            RoundedRectangle(cornerRadius: 13).strokeBorder(Color(nsColor: .separatorColor).opacity(0.40), lineWidth: 0.6)
                .allowsHitTesting(false)
        }
    }
}

// Use the property wrapper on SDKs that also expose a State macro.
private typealias SettingsFieldState<Value> = SwiftUI.State<Value>

@MainActor
private struct SettingsCard: View {
    @ObservedObject var usage: Usage
    @AppStorage(refreshIntervalKey) private var interval = RefreshInterval.minute
    @SettingsFieldState private var proxyDraft = ""
    @SettingsFieldState private var invalidProxy = false
    let choosePath: () -> Void
    let changeInterval: (RefreshInterval) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.text("path")).font(.subheadline.weight(.medium))
                Text(usage.displayedPath ?? L10n.text("no_file"))
                    .font(.caption).foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(usage.displayedPath ?? L10n.text("no_file"))
                Button(L10n.text("choose"), action: choosePath)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.text("proxy")).font(.subheadline.weight(.medium))
                HStack {
                    TextField(L10n.text("proxy"), text: $proxyDraft, prompt: Text("http://proxy.example:8080"))
                        .labelsHidden()
                        .onSubmit(saveProxy)
                        .onChange(of: proxyDraft) { _ in invalidProxy = false }
                    Button(L10n.text("apply_proxy"), action: saveProxy)
                }
                Text(L10n.text(invalidProxy ? "invalid_proxy" : "proxy_help"))
                    .font(.caption)
                    .foregroundStyle(invalidProxy ? Color.red : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            Picker(L10n.text("frequency"), selection: $interval) {
                Text(L10n.text("seconds")).tag(RefreshInterval.halfMinute)
                Text(L10n.text("minute")).tag(RefreshInterval.minute)
                Text(L10n.text("five")).tag(RefreshInterval.fiveMinutes)
            }
            .onChange(of: interval, perform: changeInterval)
        }
        .padding(15)
        .frame(width: 380, alignment: .leading)
        .onAppear { proxyDraft = usage.proxy.address }
    }

    private func saveProxy() {
        guard let proxy = ProxyConfiguration(proxyDraft) else {
            invalidProxy = true
            return
        }
        usage.setProxy(proxy)
        proxyDraft = proxy.address
        invalidProxy = false
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let usage = Usage()
    private var status: NSStatusItem!
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private var hovering = false
    private var fallback: Timer?
    private var settingsWindow: NSWindow?
    private var refreshInterval: RefreshInterval {
        RefreshInterval(storedSeconds: UserDefaults.standard.integer(forKey: refreshIntervalKey))
    }
    private var hoverWork: DispatchWorkItem?
    private var localClick: Any?
    private var globalClick: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = status.button {
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            (button.cell as? NSButtonCell)?.highlightsBy = []
            if !CommandLine.arguments.contains("--hover-test") {
                button.addTrackingArea(NSTrackingArea(rect: .zero,
                    options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                    owner: self, userInfo: nil))
            }
        }
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.contentViewController = NSHostingController(rootView: LimitCard(usage: usage))
        usage.onChange = { [weak self] in
            self?.render()
            DispatchQueue.main.async { if self?.panel.isVisible == true { self?.placeCard() } }
        }
        render()

        if CommandLine.arguments.contains("--hover-test") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.enter() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                guard self.panel.isVisible else { print("FAIL: hover did not open"); exit(1) }
                self.leave()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                guard !self.panel.isVisible else { print("FAIL: exit did not close"); exit(1) }
                self.usage.stop()
                print("PASS: single transparent-border panel opens on enter and closes on exit")
                exit(0)
            }
            return
        }

        if CommandLine.arguments.contains("--settings-test") {
            runSettingsSmokeTest()
            return
        }
        // Keep development builds out of Login Items.
        if Bundle.main.object(forInfoDictionaryKey: "CodexMenuHomebrew") as? Bool == true {
            do {
                try LoginItem.setUpOnce()
            } catch {
                Logger(subsystem: "dev.codexmenu.local", category: "LoginItem")
                    .error("Login item registration failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        usage.refresh()
        scheduleFallback(refreshInterval)
    }

    private func scheduleFallback(_ interval: RefreshInterval) {
        fallback?.invalidate()
        let timer = Timer(timeInterval: TimeInterval(interval.rawValue), repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.usage.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        fallback = timer
    }

    private func render() {
        guard let button = status.button else { return }
        let statusColor: NSColor? = usage.hasError ? .systemRed : (usage.limits.any ? .systemGreen : nil)
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        let labelText = usage.limits.menuBarLabel ?? ""
        let label = NSAttributedString(string: labelText,
            attributes: [.font: font, .foregroundColor: NSColor.labelColor])
        let size = NSSize(width: ceil(27 + label.size().width + (statusColor == nil ? 0 : 10)), height: 19)
        let appearance = button.effectiveAppearance
        let hovered = hovering
        let image = NSImage(size: size, flipped: false) { _ in
            appearance.performAsCurrentDrawingAppearance {
                let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                let tint = dark
                    ? NSColor(srgbRed: 0.75, green: 0.68, blue: 1.0, alpha: 1)
                    : NSColor(srgbRed: 0.38, green: 0.26, blue: 0.63, alpha: 1)
                let capsule = NSBezierPath(roundedRect: NSRect(x: 0.5, y: 1, width: size.width - 1, height: 17),
                                           xRadius: 8.5, yRadius: 8.5)
                tint.withAlphaComponent(dark ? (hovered ? 0.36 : 0.25) : (hovered ? 0.22 : 0.13)).setFill()
                capsule.fill()
                tint.withAlphaComponent(dark ? 0.34 : 0.19).setStroke()
                capsule.lineWidth = 0.65
                capsule.stroke()

                tint.setStroke()
                let robot = NSBezierPath(roundedRect: NSRect(x: 7, y: 5.2, width: 10, height: 7.3),
                                         xRadius: 2.2, yRadius: 2.2)
                robot.move(to: NSPoint(x: 12, y: 12.5))
                robot.line(to: NSPoint(x: 12, y: 14.5))
                robot.lineWidth = 1
                robot.lineCapStyle = .round
                robot.stroke()
                tint.setFill()
                for x in [9.4, 13.2] {
                    NSBezierPath(ovalIn: NSRect(x: x, y: 8, width: 1.5, height: 1.5)).fill()
                }

                label.draw(at: NSPoint(x: 22, y: (19 - label.size().height) / 2))
                if let statusColor {
                    statusColor.setFill()
                    NSBezierPath(ovalIn: NSRect(x: 27 + label.size().width, y: 7, width: 5, height: 5)).fill()
                }
            }
            return true
        }
        image.isTemplate = false
        button.highlight(false)
        button.title = ""
        button.image = image
        button.imagePosition = .imageOnly
        button.toolTip = nil
        let state = usage.hasError ? L10n.text("offline") : (usage.limits.headline?.cardTitle ?? "Codex")
        button.setAccessibilityLabel(state + (usage.limits.any ? ": " + labelText : ""))
    }

    @objc(mouseEntered:) private func mouseEntered(_ event: NSEvent) { enter() }
    @objc(mouseExited:) private func mouseExited(_ event: NSEvent) { leave() }

    private func enter() {
        hovering = true
        render()
        hoverWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let button = self.status.button else { return }
            if !CommandLine.arguments.contains("--hover-test"), let window = button.window {
                let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
                guard rect.contains(NSEvent.mouseLocation) else { return }
            }
            self.showCard()
        }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: work)
    }

    private func leave() {
        hovering = false
        render()
        hoverWork?.cancel()
        closeCard()
    }

    private func showCard() {
        guard !panel.isVisible, placeCard() else { return }
        if !CommandLine.arguments.contains("--hover-test") { usage.refresh() }
        panel.orderFrontRegardless()
        let masks: NSEvent.EventTypeMask = [.leftMouseDown,.rightMouseDown,.otherMouseDown]
        localClick = NSEvent.addLocalMonitorForEvents(matching: masks) { [weak self] event in
            if let self, event.window !== self.status.button?.window,
               event.window !== self.panel.contentViewController?.view.window { self.closeCard() }
            return event
        }
        globalClick = NSEvent.addGlobalMonitorForEvents(matching: masks) { [weak self] _ in
            DispatchQueue.main.async { self?.closeCard() }
        }
    }

    @discardableResult
    private func placeCard() -> Bool {
        guard let button = status.button, let window = button.window,
              let view = panel.contentViewController?.view,
              let screen = window.screen ?? NSScreen.main else { return false }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        guard size.width > 0, size.height > 0 else { return false }
        let visible = screen.visibleFrame
        let x = min(max(anchor.midX - size.width / 2, visible.minX + 6), visible.maxX - size.width - 6)
        let y = min(anchor.minY - 5, visible.maxY - 3) - size.height
        panel.setFrame(NSRect(x: x, y: max(y, visible.minY + 6), width: size.width, height: size.height),
                       display: true)
        return true
    }

    private func closeCard() {
        if panel.isVisible { panel.orderOut(nil) }
        removeClickMonitors()
    }

    private func removeClickMonitors() {
        if let localClick { NSEvent.removeMonitor(localClick); self.localClick = nil }
        if let globalClick { NSEvent.removeMonitor(globalClick); self.globalClick = nil }
    }

    @objc private func toggle() {
        guard let button = status.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            hoverWork?.cancel()
            closeCard()
            let menu = NSMenu()
            let settings = NSMenuItem(title: L10n.text("menu_settings"),
                                      action: #selector(openSettings), keyEquivalent: "")
            settings.target = self
            settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
            menu.addItem(settings)
            menu.addItem(.separator())
            menu.addItem(withTitle: L10n.text("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height), in: button)
            return
        }
        hoverWork?.cancel()
        showCard()
    }

    @objc private func openSettings() {
        hoverWork?.cancel()
        closeCard()
        let window: NSWindow
        if let existing = settingsWindow {
            window = existing
        } else {
            let card = SettingsCard(usage: usage, choosePath: { [weak self] in
                self?.chooseCodexFile()
            }, changeInterval: { [weak self] interval in
                self?.scheduleFallback(interval)
            })
            window = NSWindow(contentViewController: NSHostingController(rootView: card))
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.title = L10n.text("settings")
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func chooseCodexFile() {
        guard let window = settingsWindow else { return }
        let picker = NSOpenPanel()
        picker.title = L10n.text("picker")
        picker.canChooseFiles = true
        picker.canChooseDirectories = false
        picker.treatsFilePackagesAsDirectories = true
        picker.allowsMultipleSelection = false
        picker.directoryURL = usage.displayedPath.map {
            URL(fileURLWithPath: $0).deletingLastPathComponent()
        }
        picker.beginSheetModal(for: window) { [weak self, weak window] response in
            guard let self, response == .OK, let url = picker.url else { return }
            guard CodexExecutable.isExecutableFile(url.path) else {
                let error = NSAlert()
                error.messageText = L10n.text("invalid_file")
                if let window { error.beginSheetModal(for: window) }
                return
            }
            self.usage.setCustomPath(url.path)
        }
    }

    private func runSettingsSmokeTest() {
        scheduleFallback(.halfMinute)
        guard let oldTimer = fallback, oldTimer.timeInterval == 30 else { exit(1) }
        scheduleFallback(.fiveMinutes)
        guard !oldTimer.isValid, fallback?.timeInterval == 300 else { exit(1) }
        fallback?.invalidate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.openSettings()
            guard let window = self.settingsWindow, window.isVisible, window.title == L10n.text("settings") else { exit(1) }
            window.close()
            guard !window.isVisible else { exit(1) }
            self.openSettings()
            guard self.settingsWindow === window, window.isVisible else { exit(1) }
            window.close()
            print("PASS: standalone Settings window opens, closes, and reopens; timer reschedules")
            exit(0)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        fallback?.invalidate()
        hoverWork?.cancel()
        removeClickMonitors()
        usage.stop()
    }
}
