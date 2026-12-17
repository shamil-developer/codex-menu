import Foundation

public enum L10n {
    private static let resources: Bundle = {
        #if SWIFT_PACKAGE
        Bundle.module
        #else
        Bundle.main
        #endif
    }()

    public static let supported = ["en", "ru", "es", "fr", "de", "pt", "ja", "zh-Hans"]

    public static func language(for preferences: [String]) -> String {
        Bundle.preferredLocalizations(from: supported, forPreferences: preferences).first ?? "en"
    }

    private static let activeLanguage = language(for: Locale.preferredLanguages)

    private static func bundle(for language: String) -> Bundle? {
        let directory = resources.localizations.first {
            $0.caseInsensitiveCompare(language) == .orderedSame
        } ?? language
        return resources.url(forResource: directory, withExtension: "lproj").flatMap(Bundle.init(url:))
    }

    private static let activeBundle = bundle(for: activeLanguage)
    private static let fallback = bundle(for: "en")

    public static func text(_ key: String, language: String? = nil) -> String {
        let selected = language.map { bundle(for: $0) } ?? activeBundle
        let result = (selected ?? fallback)?.localizedString(forKey: key, value: nil, table: nil)
        if let result, result != key { return result }
        return fallback?.localizedString(forKey: key, value: nil, table: nil) ?? key
    }

    public static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale(identifier: activeLanguage), arguments: arguments)
    }
}
