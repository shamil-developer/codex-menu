import Foundation

public enum CodexExecutable: Equatable {
    case found(String)
    case invalidOverride
    case notFound

    public static func resolve(selectedPath: String?, home: String, path: String?,
                               isExecutable: (String) -> Bool) -> Self {
        if let selectedPath {
            return selectedPath.hasPrefix("/") && isExecutable(selectedPath)
                ? .found(selectedPath) : .invalidOverride
        }
        let standard = [
            "/Applications/Codex.app/Contents/Resources/codex",
            "\(home)/Applications/Codex.app/Contents/Resources/codex",
            "/opt/homebrew/bin/codex", "/usr/local/bin/codex", "\(home)/.local/bin/codex"
        ]
        let additional = (path ?? "").split(separator: ":")
            .filter { $0.hasPrefix("/") }
            .map { URL(fileURLWithPath: String($0)).appendingPathComponent("codex").path }
        return (standard + additional).first(where: isExecutable).map(Self.found) ?? .notFound
    }

    public static func isExecutableFile(_ path: String) -> Bool {
        let fs = FileManager.default
        var directory: ObjCBool = false
        return fs.fileExists(atPath: path, isDirectory: &directory) && !directory.boolValue
            && fs.isExecutableFile(atPath: path)
    }
}
