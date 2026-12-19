import AppKit
import Darwin
#if SWIFT_PACKAGE
import CodexMenuCore
#endif

@main
struct Launcher {
    @MainActor static func main() {
        signal(SIGPIPE, SIG_IGN)
        if CommandLine.arguments.contains("--language-test") {
            print(L10n.text("settings"))
            return
        }
        if CommandLine.arguments.contains("--setup-login") {
            do {
                try LoginItem.setUpOnce()
            } catch {
                fputs("Could not set up Codex Menu at login. Check Login Items in System Settings. \(error.localizedDescription)\n", stderr)
                exit(EXIT_FAILURE)
            }
            return
        }
        if CommandLine.arguments.contains("--probe") {
            let usage = Usage()
            usage.refresh()
            let deadline = Date().addingTimeInterval(10)
            while !usage.limits.any && !usage.hasError && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            }
            print("Live Codex limit window: \(usage.limits.any); reset credits field: \(usage.resets != nil)")
            let ok = usage.limits.any && !usage.hasError
            usage.stop()
            exit(ok ? 0 : 1)
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        withExtendedLifetime(delegate) {}
    }
}
