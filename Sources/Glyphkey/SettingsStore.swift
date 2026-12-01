import Foundation
import GlyphkeyCore

struct Settings: Codable, Equatable {
    var trigger: Trigger = .standard
}

/// Settings as JSON in the data directory. GLYPHKEY_DATA_DIR overrides the directory.
struct SettingsStore {
    let directory: URL

    static func standard() -> SettingsStore {
        let directory = ProcessInfo.processInfo.environment["GLYPHKEY_DATA_DIR"].map { URL(filePath: $0) }
            ?? URL.applicationSupportDirectory.appending(path: "Glyphkey")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return SettingsStore(directory: directory)
    }

    private var file: URL { directory.appending(path: "settings.json") }

    func load() -> Settings {
        guard let data = try? Data(contentsOf: file) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: data)) ?? Settings()
    }

    func save(_ settings: Settings) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(settings).write(to: file, options: .atomic)
    }
}
