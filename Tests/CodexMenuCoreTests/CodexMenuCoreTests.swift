import Foundation
import ServiceManagement
import CodexMenuCore
import Darwin

enum TestFailure: Error {
    case missingValue(file: StaticString, line: UInt)
}

@MainActor
@main
final class CodexMenuCoreTests {
    private var failures = 0

    private func expect(_ value: Bool, _ message: String = "Assertion failed", file: StaticString = #fileID, line: UInt = #line) {
        if !value {
            failures += 1
            print("  FAIL \(file):\(line): \(message)")
        }
    }

    private func equal<T: Equatable>(_ got: T, _ expected: T, file: StaticString = #fileID, line: UInt = #line) {
        expect(got == expected, "expected \(expected), got \(got)", file: file, line: line)
    }

    private func unwrap<T>(_ value: T?, file: StaticString = #fileID, line: UInt = #line) throws -> T {
        guard let value else { throw TestFailure.missingValue(file: file, line: line) }
        return value
    }

    static func main() {
        let suite = CodexMenuCoreTests()
        let cases: [(String, () throws -> Void)] = [
            ("weekly window in either position", suite.testWeeklyWindowCanBePrimaryOrSecondary),
            ("weekly-only and five-hour-only labels", suite.testSingleWindowLabels),
            ("two windows and the lower remaining percentage", suite.testMostUsedWindowSetsTheHeadline),
            ("other durations and a bad sibling", suite.testOtherDurationAndMalformedSibling),
            ("Codex executable selection", suite.testCodexExecutableSelection),
            ("proxy URL validation and child environment", suite.testProxyConfiguration),
            ("refresh interval options and default", suite.testRefreshInterval),
            ("login setup runs once and respects removal", suite.testLoginItemOnce),
            ("login setup respects macOS approval and existing items", suite.testLoginItemStatus),
            ("login setup never retries after an error", suite.testLoginItemError),
            ("language selection and translation catalogues", suite.testLocalizations),
            ("clamped percentage", suite.testRemainingIsClamped),
            ("Codex quota bucket and unrelated events", suite.testCodexBucketWinsAndOtherEventsAreIgnored),
            ("partial and malformed payloads", suite.testPartialOrMalformedPayloadDoesNotInventValues),
            ("credit count and expiry groups", suite.testResetCountIsAuthoritativeAndDatesAreGrouped),
            ("unavailable credit details", suite.testUnknownCreditDetailsAreNotZero),
            ("split JSON lines and invalid input", suite.testSplitJsonLinesAndInvalidLine),
            ("stale reply after timeout", suite.testTimedOutReplyCannotSatisfyNextRequest),
            ("connection failure and recovery", suite.testDisconnectKeepsLastValuesAndRecoveryClearsError)
        ]
        for (name, test) in cases {
            let before = suite.failures
            do { try test() }
            catch { suite.failures += 1; print("  FAIL: \(error)") }
            print("\(suite.failures == before ? "PASS" : "FAIL"): \(name)")
        }
        print("\(cases.count) tests, \(suite.failures) failed assertions")
        if suite.failures > 0 { exit(1) }
    }

    private func window(_ minutes: Int, _ used: Double, reset: Double = 1_800_000_000) -> [String: Any] {
        ["windowDurationMins": minutes, "usedPercent": used, "resetsAt": reset]
    }

    func testProxyConfiguration() throws {
        let inherited = ["PATH": "/usr/bin", "https_proxy": "http://old.example:8080",
                         "NO_PROXY": "*", "no_proxy": "example.com"]
        let automatic = try unwrap(ProxyConfiguration(" \n "))
        equal(automatic, .automatic)
        equal(automatic.environment(for: inherited), inherited)

        let address = "http://proxy.example:3128"
        let configured = try unwrap(ProxyConfiguration(" \(address) "))
        equal(configured.address, address)
        let environment = configured.environment(for: inherited)
        for key in ["HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "http_proxy", "https_proxy", "all_proxy"] {
            equal(environment[key], address)
        }
        equal(environment["PATH"], inherited["PATH"])
        expect(environment["NO_PROXY"] == nil)
        expect(environment["no_proxy"] == nil)
        expect(ProxyConfiguration("https://[::1]:8080") != nil)

        for invalid in ["proxy.example:8080", "http://", "http://proxy.example:0",
                        "http://proxy.example:65536", "ftp://proxy.example", "http://user:password@proxy.example",
                        "http://proxy.example/resource", "http://proxy.example/?q=1"] {
            expect(ProxyConfiguration(invalid) == nil, "accepted \(invalid)")
        }
    }

    func testWeeklyWindowCanBePrimaryOrSecondary() throws {
        for swap in [false, true] {
            let b = ["primary": window(swap ? 10_080 : 300, swap ? 29.6 : 8),
                     "secondary": window(swap ? 300 : 10_080, swap ? 8 : 29.6)]
            let value = try unwrap(Limits.decode(["rateLimits": b], isEvent: false)?.windows.first)
            equal(value.remaining, 70)
            equal(value.reset, Date(timeIntervalSince1970: 1_800_000_000))
        }
    }

    func testSingleWindowLabels() throws {
        for (minutes, label, title) in [(10_080, "70%", L10n.text("weekly")), (300, "70% · " + L10n.format("hours", 5), L10n.format("timed", L10n.format("hours", 5)))] {
            let limits = try unwrap(Limits.decode(["rateLimits": ["secondary": window(minutes, 30)]], isEvent: false))
            equal(limits.windows.count, 1)
            equal(limits.menuBarLabel, label)
            equal(limits.headline?.cardTitle, title)
        }
    }

    func testMostUsedWindowSetsTheHeadline() throws {
        for (weekly, hourly, expected) in [(30.0, 88.0, "12% · " + L10n.format("hours", 5)), (90.0, 80.0, "10% · " + L10n.text("week")), (70.0, 70.0, "30% · " + L10n.text("week"))] {
            let root = ["rateLimits": ["primary": window(300, hourly, reset: 1_800_000_100),
                                       "secondary": window(10_080, weekly)]]
            let limits = try unwrap(Limits.decode(root, isEvent: false))
            equal(limits.windows.map(\.duration), [10_080, 300])
            equal(limits.windows.last?.reset, Date(timeIntervalSince1970: 1_800_000_100))
            equal(limits.menuBarLabel, expected)
        }
    }

    func testOtherDurationAndMalformedSibling() throws {
        let bucket: [String: Any] = ["primary": ["usedPercent": "invalid"], "secondary": window(1_440, 40)]
        let limits = try unwrap(Limits.decode(["rateLimits": bucket], isEvent: true))
        equal(limits.windows.count, 1)
        equal(limits.headline?.cardTitle, L10n.text("daily"))
        equal(limits.menuBarLabel, "60% · " + L10n.format("days", 1))
        let unknown = try unwrap(Limits.decode(["rateLimits": ["primary": ["usedPercent": 25]]], isEvent: false))
        equal(unknown.menuBarLabel, "75%")
        equal(unknown.headline?.cardTitle, L10n.text("limit"))
        let custom = try unwrap(Limits.decode(["rateLimits": ["primary": window(90, 50)]], isEvent: false))
        equal(custom.menuBarLabel, "50% · " + L10n.format("minutes", 90))
    }

    func testCodexExecutableSelection() {
        let bundled = "/Applications/Codex.app/Contents/Resources/codex"
        let files = Set([bundled, "/custom/codex", "/another/codex", "relative/codex"])
        func resolve(_ path: String?, _ search: String = "") -> CodexExecutable {
            CodexExecutable.resolve(selectedPath: path, home: "/home", path: search, isExecutable: files.contains)
        }
        equal(resolve(nil), .found(bundled))
        equal(resolve("/custom/codex"), .found("/custom/codex"))
        equal(resolve("/missing/codex"), .invalidOverride)
        equal(resolve("relative/codex"), .invalidOverride)
        func search(_ path: String) -> CodexExecutable {
            CodexExecutable.resolve(selectedPath: nil, home: "/home", path: path) { files.contains($0) && $0 != bundled }
        }
        equal(search(":relative:/another:/custom"), .found("/another/codex"))
        equal(search(":relative:"), .notFound)
    }

    func testRefreshInterval() {
        equal(RefreshInterval.allCases.map(\.rawValue), [30, 60, 300])
        equal(RefreshInterval(storedSeconds: 30), .halfMinute)
        equal(RefreshInterval(storedSeconds: 60), .minute)
        equal(RefreshInterval(storedSeconds: 300), .fiveMinutes)
        equal(RefreshInterval(storedSeconds: 0), .minute)
        equal(RefreshInterval(storedSeconds: 42), .minute)
    }

    private func withLoginDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "dev.codexmenu.tests.\(UUID().uuidString)"
        let defaults = try unwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    func testLoginItemOnce() throws {
        for initial in [SMAppService.Status.notRegistered, .notFound] {
            try withLoginDefaults { defaults in
                var count = 0
                try LoginItem.setUpOnce(defaults: defaults, status: { initial }) { count += 1 }
                equal(count, 1)
                // The user removes the item in System Settings, then opens a new version.
                try LoginItem.setUpOnce(defaults: defaults, status: { .notRegistered }) { count += 1 }
                equal(count, 1)
            }
        }
    }

    func testLoginItemStatus() throws {
        for initial in [SMAppService.Status.enabled, .requiresApproval] {
            try withLoginDefaults { defaults in
                for status in [initial, .notRegistered] {
                    try LoginItem.setUpOnce(defaults: defaults, status: { status }) {
                        self.expect(false, "Unexpected login item registration")
                    }
                }
            }
        }
    }

    func testLoginItemError() throws {
        try withLoginDefaults { defaults in
            do {
                try LoginItem.setUpOnce(defaults: defaults, status: { .notRegistered }) {
                    throw CocoaError(.userCancelled)
                }
                expect(false, "Registration error was swallowed")
            } catch CocoaError.userCancelled {}
            try LoginItem.setUpOnce(defaults: defaults, status: { .notRegistered }) {
                self.expect(false, "Retried login setup")
            }
        }
    }

    func testLocalizations() {
        equal(L10n.language(for: ["es-MX"]), "es")
        equal(L10n.language(for: ["zh-CN"]), "zh-Hans")
        equal(L10n.language(for: ["fi-FI"]), "en")
        let labels = ["Settings", "Настройки", "Ajustes", "Réglages", "Einstellungen", "Ajustes", "設定", "设置"]
        equal(L10n.supported.map { L10n.text("settings", language: $0) }, labels)
        equal(L10n.text("settings", language: "fi"), "Settings")
        for language in L10n.supported {
            expect(L10n.text("invalid_path", language: language) != "invalid_path")
            expect(L10n.text("expiry", language: language).contains("%2$@"))
        }
        expect(L10n.format("expiry", 2, "DATE").contains("DATE"))
    }

    func testRemainingIsClamped() throws {
        for (used, expected) in [(140.0, 0), (-4.0, 100), (100.0, 0)] {
            let result = ["rateLimits": ["primary": window(10_080, used)]]
            equal(try unwrap(Limits.decode(result, isEvent: false)?.headline).remaining, expected)
        }
    }

    func testCodexBucketWinsAndOtherEventsAreIgnored() throws {
        let root: [String: Any] = [
            "rateLimits": ["primary": window(10_080, 80)],
            "rateLimitsByLimitId": ["codex": ["primary": window(10_080, 20)]]
        ]
        equal(Limits.decode(root, isEvent: false)?.headline?.remaining, 80)
        let event: [String: Any] = ["rateLimits": ["limitId": "other", "primary": window(10_080, 50)]]
        equal(nil, Limits.decode(event, isEvent: true))
    }

    func testPartialOrMalformedPayloadDoesNotInventValues() {
        equal(nil, Limits.decode([:], isEvent: false))
        equal(nil, Limits.decode(["rateLimits": ["primary": ["usedPercent": "40", "windowDurationMins": 10_080]]], isEvent: false))
        let noReset = Limits.decode(["rateLimits": ["primary": ["usedPercent": 40, "windowDurationMins": 10_080]]], isEvent: false)
        equal(noReset?.headline?.remaining, 60)
        equal(nil, noReset?.headline?.reset)
    }

    func testResetCountIsAuthoritativeAndDatesAreGrouped() throws {
        let resetObject: [String: Any] = ["availableCount": 4, "credits": [
            ["status": "available", "expiresAt": 1_800_000_000],
            ["status": "available", "expiresAt": 1_800_000_000],
            ["status": "available", "expiresAt": 1_800_172_800],
            ["status": "redeemed", "expiresAt": 1_800_172_800]
        ]]
        let credits = try unwrap(ResetCredits.decode(["rateLimitResetCredits": resetObject]))
        equal(credits.availableCount, 4)
        equal(credits.expirationGroups.map(\.count), [2, 1])
        equal(credits.expirationGroups.map(\.day), credits.expirationGroups.map(\.day).sorted())
    }

    func testUnknownCreditDetailsAreNotZero() {
        equal(true, ResetCredits.decode([:]) == nil)
        equal(true, ResetCredits.decode(["rateLimitResetCredits": NSNull()]) == nil)
        let value = ResetCredits.decode(["rateLimitResetCredits": ["availableCount": 2, "credits": NSNull()]])
        equal(value?.availableCount, 2)
        equal(value?.expirationGroups.count, 0)
    }

    func testSplitJsonLinesAndInvalidLine() throws {
        var reader = RPCLineBuffer()
        equal(true, reader.append(Data("{\"id\":".utf8)).isEmpty)
        let messages = reader.append(Data("1}\ninvalid\n{\"method\":\"updated\"}\n".utf8))
        equal(messages.count, 2)
        equal(messages.first?["id"] as? Int, 1)
        equal(messages.last?["method"] as? String, "updated")
        equal(true, reader.append(Data("{\"stale\":".utf8)).isEmpty)
        reader.clear()
        let fresh = reader.append(Data("{\"id\":2}\n".utf8))
        equal(fresh.first?["id"] as? Int, 2)
    }

    func testTimedOutReplyCannotSatisfyNextRequest() {
        var pending = RPCRequests()
        let old = pending.begin()
        equal(true, pending.expire(old))
        let next = pending.begin()
        expect(old != next)
        equal(false, pending.accept(old))
        equal(true, pending.accept(next))
        equal(nil, pending.pending)
    }

    func testDisconnectKeepsLastValuesAndRecoveryClearsError() throws {
        var state = UsageState()
        let weekly = try unwrap(Limits.decode(["rateLimits": ["primary": window(10_080, 30)]], isEvent: false))
        state.apply(weekly)
        state.fail()
        equal(true, state.hasError)
        equal(state.limits.headline?.remaining, 70)
        state.apply(weekly)
        equal(false, state.hasError)
    }
}
