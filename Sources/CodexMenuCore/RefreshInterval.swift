public enum RefreshInterval: Int, CaseIterable {
    case halfMinute = 30
    case minute = 60
    case fiveMinutes = 300

    public init(storedSeconds: Int) {
        self = Self(rawValue: storedSeconds) ?? .minute
    }
}
