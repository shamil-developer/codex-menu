import Foundation

public struct LimitWindow: Decodable, Equatable {
    public let usedPercent: Double
    public let windowDurationMins: Int?
    public let resetsAt: Double?
    public var remaining: Int { Int(max(0, min(100, 100 - usedPercent)).rounded()) }
    public var reset: Date? { resetsAt.flatMap { $0.isFinite ? Date(timeIntervalSince1970: $0) : nil } }

    public var duration: Int? { windowDurationMins.flatMap { $0 > 0 ? $0 : nil } }

    public var shortDurationLabel: String? {
        guard let duration else { return nil }
        if duration == 10_080 { return L10n.text("week") }
        if duration % 1_440 == 0 { return L10n.format("days", duration / 1_440) }
        if duration % 60 == 0 { return L10n.format("hours", duration / 60) }
        return L10n.format("minutes", duration)
    }

    public var cardTitle: String {
        switch duration {
        case 10_080: return L10n.text("weekly")
        case 1_440: return L10n.text("daily")
        default: return shortDurationLabel.map { L10n.format("timed", $0) } ?? L10n.text("limit")
        }
    }
}

public struct Limits: Equatable {
    public let windows: [LimitWindow]
    public var any: Bool { !windows.isEmpty }

    public var headline: LimitWindow? {
        windows.min { lhs, rhs in
            let left = min(100, max(0, lhs.usedPercent))
            let right = min(100, max(0, rhs.usedPercent))
            if left != right { return left > right }
            return (lhs.duration ?? 0) > (rhs.duration ?? 0)
        }
    }

    public var menuBarLabel: String? {
        guard let headline else { return nil }
        let percentage = "\(headline.remaining)%"
        if windows.count == 1 && headline.duration == 10_080 { return percentage }
        return headline.shortDurationLabel.map { "\(percentage) · \($0)" } ?? percentage
    }

    private struct Bucket: Decodable {
        let limitId: String?
        let primary: LimitWindow?
        let secondary: LimitWindow?

        private enum CodingKeys: String, CodingKey { case limitId, primary, secondary }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            limitId = try c.decodeIfPresent(String.self, forKey: .limitId)
            primary = try? c.decodeIfPresent(LimitWindow.self, forKey: .primary)
            secondary = try? c.decodeIfPresent(LimitWindow.self, forKey: .secondary)
        }
    }

    public static func decode(_ payload: [String: Any], isEvent: Bool) -> Limits? {
        let buckets = payload["rateLimitsByLimitId"] as? [String: Any]
        guard let value = buckets?["codex"] ?? payload["rateLimits"],
              let data = try? JSONSerialization.data(withJSONObject: value),
              let b = try? JSONDecoder().decode(Bucket.self, from: data) else { return nil }
        if isEvent, let id = b.limitId, id != "codex" { return nil }
        let windows = [b.primary, b.secondary].compactMap { $0 }
            .filter { $0.usedPercent.isFinite }
            .sorted { ($0.duration ?? 0) > ($1.duration ?? 0) }
        let limits = Limits(windows: windows)
        return limits.any ? limits : nil
    }
}

public struct ResetCredits: Decodable {
    public let availableCount: Int
    let credits: [Credit]?
    struct Credit: Decodable {
        let status: String
        let expiresAt: Double?
    }

    public static func decode(_ payload: [String: Any]) -> Self? {
        guard let value = payload["rateLimitResetCredits"],
              JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value),
              let result = try? JSONDecoder().decode(Self.self, from: data),
              result.availableCount >= 0 else { return nil }
        return result
    }

    public var expirationGroups: [(day: Date, count: Int)] {
        let calendar = Calendar.current
        let dated = (credits ?? []).compactMap { credit -> Date? in
            guard credit.status == "available", let t = credit.expiresAt, t.isFinite else { return nil }
            return calendar.startOfDay(for: Date(timeIntervalSince1970: t))
        }
        let days = Array(dated.sorted().prefix(availableCount))
        return Dictionary(grouping: days, by: { $0 })
            .map { (day: $0.key, count: $0.value.count) }.sorted { $0.day < $1.day }
    }
}


public struct RPCLineBuffer {
    private var bytes = Data()
    public init() {}

    public mutating func clear() { bytes.removeAll() }

    public mutating func append(_ chunk: Data) -> [[String: Any]] {
        bytes.append(chunk)
        var messages: [[String: Any]] = []
        while let mark = bytes.firstIndex(of: 10) {
            let line = Data(bytes[..<mark])
            bytes.removeSubrange(...mark)
            if let value = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] {
                messages.append(value)
            }
        }
        // A broken peer must not hold an unbounded line in memory.
        if bytes.count > 4 * 1024 * 1024 { clear() }
        return messages
    }
}

public struct RPCRequests {
    private var lastID = 0
    public private(set) var pending: Int?
    public init() {}

    public mutating func begin() -> Int {
        lastID += 1
        pending = lastID
        return lastID
    }

    public mutating func accept(_ id: Int) -> Bool {
        guard pending == id else { return false }
        pending = nil
        return true
    }

    public mutating func expire(_ id: Int) -> Bool { accept(id) }
    public mutating func clear() { pending = nil }
}

public struct UsageState {
    public private(set) var limits = Limits(windows: [])
    public private(set) var resets: ResetCredits?
    public private(set) var hasError = false

    public init() {}

    public mutating func apply(_ value: Limits) { limits = value; hasError = false }
    public mutating func setResets(_ value: ResetCredits?) { resets = value }
    public mutating func fail() { hasError = true }
}
