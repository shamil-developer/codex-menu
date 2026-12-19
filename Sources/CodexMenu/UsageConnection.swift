import Foundation
import OSLog
import SwiftUI
#if SWIFT_PACKAGE
import CodexMenuCore
#endif

enum ConnectionIssue: String {
    case notFound, invalidPath, launchFailed, disconnected, timeout, requestFailed, noLimits

    var message: String {
        switch self {
        case .notFound: return L10n.text("not_found")
        case .invalidPath: return L10n.text("invalid_path")
        case .launchFailed: return L10n.text("launch_failed")
        case .disconnected: return L10n.text("disconnected")
        case .timeout: return L10n.text("timeout")
        case .requestFailed: return L10n.text("request_failed")
        case .noLimits: return L10n.text("no_limits")
        }
    }
}

// One stdin/stdout connection. Only initialize, a read request, and usage events.
@MainActor
final class Usage: ObservableObject {
    @Published private(set) var state = UsageState()
    var limits: Limits { state.limits }
    var hasError: Bool { state.hasError }
    var resets: ResetCredits? { state.resets }
    @Published private(set) var issue: ConnectionIssue?
    private let log = Logger(subsystem: "dev.codexmenu.local", category: "Connection")
    private let defaults = UserDefaults.standard
    private let pathKey = "codexExecutablePath"
    private let proxyKey = "codexProxyURL"
    private var customPath: String? { defaults.string(forKey: pathKey) }
    var proxy: ProxyConfiguration { ProxyConfiguration(defaults.string(forKey: proxyKey) ?? "") ?? .automatic }
    private var executable: CodexExecutable {
        CodexExecutable.resolve(
            selectedPath: customPath,
            home: FileManager.default.homeDirectoryForCurrentUser.path,
            path: ProcessInfo.processInfo.environment["PATH"],
            isExecutable: CodexExecutable.isExecutableFile
        )
    }

    var displayedPath: String? {
        if let customPath { return customPath }
        if case .found(let path) = executable { return path }
        return nil
    }

    func setCustomPath(_ path: String) {
        defaults.set(path, forKey: pathKey)
        log.notice("Changed Codex executable preference")
        stop()
        refresh()
    }

    func setProxy(_ configuration: ProxyConfiguration) {
        guard configuration != proxy else { return }
        if configuration == .automatic {
            defaults.removeObject(forKey: proxyKey)
        } else {
            defaults.set(configuration.address, forKey: proxyKey)
        }
        stop()
        refresh()
    }

    var onChange: (() -> Void)?
    private var child: Process?
    private var input: FileHandle?
    private var output: FileHandle?
    private var buffer = RPCLineBuffer()
    private var requests = RPCRequests()
    private var ready = false
    private var timer: DispatchWorkItem?

    func refresh() {
        guard requests.pending == nil else { return }
        if child?.isRunning != true { start() }
        else if ready { read() }
    }

    private func start() {
        stop()
        let path: String
        switch executable {
        case .found(let executable): path = executable
        case .invalidOverride: fail(.invalidPath); return
        case .notFound: fail(.notFound); return
        }
        log.debug("Starting Codex app-server")
        let child = Process(), inPipe = Pipe(), outPipe = Pipe()
        child.executableURL = URL(fileURLWithPath: path)
        child.arguments = ["app-server"]
        child.environment = proxy.environment(for: ProcessInfo.processInfo.environment)
        child.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        child.standardInput = inPipe
        child.standardOutput = outPipe
        child.standardError = FileHandle.nullDevice
        self.child = child
        input = inPipe.fileHandleForWriting
        output = outPipe.fileHandleForReading
        outPipe.fileHandleForReading.readabilityHandler = { [weak self, weak child] handle in
            let bytes = handle.availableData
            DispatchQueue.main.async {
                guard let self, let child, self.child === child else { return }
                if bytes.isEmpty { self.stop(); self.fail(.disconnected) }
                else { self.receive(bytes) }
            }
        }
        do {
            try child.run()
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            let clientInfo = ["name": "codex_menubar", "version": version ?? "0.0.0-dev"]
            send("initialize", params: ["clientInfo": clientInfo])
        } catch { stop(); fail(.launchFailed) }
    }

    private func send(_ method: String, params: [String: Any]? = nil) {
        log.debug("Sending \(method, privacy: .public)")
        let id = requests.begin()
        var message: [String: Any] = ["method": method, "id": id]
        if let params { message["params"] = params }
        guard write(message) else { stop(); fail(.disconnected); return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.requests.expire(id) else { return }
            self.stop() // Recreate a stalled connection on the next refresh.
            self.fail(.timeout)
        }
        timer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
    }

    private func read() { send("account/rateLimits/read") }

    private func write(_ value: [String: Any]) -> Bool {
        guard let input, var bytes = try? JSONSerialization.data(withJSONObject: value) else { return false }
        bytes.append(10)
        do { try input.write(contentsOf: bytes); return true } catch { return false }
    }

    private func receive(_ bytes: Data) {
        for object in buffer.append(bytes) {
            if let id = object["id"] as? Int, requests.accept(id) {
                timer?.cancel()
                guard let result = object["result"] as? [String: Any] else {
                    if !ready { stop() }
                    fail(.requestFailed); continue
                }
                if !ready {
                    ready = true
                    if write(["method": "initialized"]) { read() }
                    else { stop(); fail(.disconnected); return }
                } else {
                    state.setResets(ResetCredits.decode(result))
                    if let value = Limits.decode(result, isEvent: false) { apply(value) }
                    else { fail(.noLimits) }
                }
            } else if object["method"] as? String == "account/rateLimits/updated",
                      let params = object["params"] as? [String: Any] {
                if params.keys.contains("rateLimitResetCredits") { state.setResets(ResetCredits.decode(params)) }
                if let value = Limits.decode(params, isEvent: true) { apply(value) }
                else { onChange?() }
            }
        }
    }

    private func apply(_ value: Limits) {
        log.debug("Received Codex limit data")
        if issue != nil { log.notice("Codex connection recovered") }
        issue = nil
        state.apply(value)
        onChange?()
    }

    private func fail(_ value: ConnectionIssue) {
        if issue != value { log.error("Codex connection: \(value.rawValue, privacy: .public)") }
        else { log.debug("Repeated Codex connection error: \(value.rawValue, privacy: .public)") }
        issue = value
        state.fail()
        onChange?()
    }

    func stop() {
        timer?.cancel()
        output?.readabilityHandler = nil
        try? input?.close()
        if let child, child.isRunning { child.terminate() }
        child = nil; input = nil; output = nil
        buffer.clear()
        ready = false; requests.clear()
    }
}
