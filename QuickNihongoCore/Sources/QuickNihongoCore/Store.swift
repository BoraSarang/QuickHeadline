import Foundation

public enum QNPaths {
    public static func appSupport() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("QuickNihongo", isDirectory: true)
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return dir
    }

    public static func dataFile() throws -> URL {
        try appSupport().appendingPathComponent("data.json")
    }

    public static func articlesDirectory() throws -> URL {
        let dir = try appSupport().appendingPathComponent("articles", isDirectory: true)
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return dir
    }

    public static func articleFile(noteKey: String) throws -> URL {
        let safe = noteKey.replacingOccurrences(of: "/", with: "_")
        return try articlesDirectory().appendingPathComponent("\(safe).html")
    }
}

public enum JSONStore {
    public struct LoadOutcome: Sendable {
        public let data: AppDataSet
        public let error: String?
        public let backupURL: URL?

        public init(data: AppDataSet, error: String? = nil, backupURL: URL? = nil) {
            self.data = data
            self.error = error
            self.backupURL = backupURL
        }
    }

    public static func load(from url: URL) -> AppDataSet {
        loadOutcome(from: url).data
    }

    public static func loadOutcome(from url: URL) -> LoadOutcome {
        guard FileManager.default.fileExists(atPath: url.path) else { return LoadOutcome(data: .empty) }
        do {
            let data = try Data(contentsOf: url)
            var value = try JSONDecoder().decode(AppDataSet.self, from: data)
            // v1 데이터는 신규 필드가 기본값으로 디코드된다. 저장 시 v2로 올린다.
            if value.version < AppDataSet.currentVersion {
                value.version = AppDataSet.currentVersion
            }
            return LoadOutcome(data: value)
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let backup = url.deletingLastPathComponent().appendingPathComponent("data.corrupt-\(stamp).json")
            try? FileManager.default.moveItem(at: url, to: backup)
            return LoadOutcome(
                data: .empty,
                error: "데이터 디코딩 실패: \(error.localizedDescription)",
                backupURL: backup
            )
        }
    }

    public static func save(_ data: AppDataSet, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = try encoder.encode(data)
        try payload.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

public enum SettingsStore {
    public static let key = "qn.settings.v2"

    public static func load(defaults: UserDefaults = .standard) -> AppSettings {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return .default
        }
        return value
    }

    public static func save(_ settings: AppSettings, defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}

public enum ArticleBodyCache {
    @discardableResult
    public static func save(html: String, noteKey: String) -> String? {
        guard let url = try? QNPaths.articleFile(noteKey: noteKey) else { return nil }
        do {
            try html.write(to: url, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return url.lastPathComponent
        } catch {
            return nil
        }
    }

    public static func clear() {
        guard let dir = try? QNPaths.articlesDirectory() else { return }
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for file in files {
            try? FileManager.default.removeItem(at: file)
        }
    }

    public static func prune(olderThan days: Int = 30) {
        guard let dir = try? QNPaths.articlesDirectory() else { return }
        let cutoff = Date().addingTimeInterval(-Double(days) * 86400)
        guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        for file in files {
            let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            if date < cutoff { try? FileManager.default.removeItem(at: file) }
        }
    }
}

public enum ArticleFactory {
    public static func noteKey(from url: URL) -> String {
        url.pathComponents.last ?? UUID().uuidString
    }

    public static func make(
        item: FeedItem,
        extracted: ExtractedArticle,
        source: Source,
        category: String,
        rawHTMLPath: String? = nil
    ) -> Article {
        let url = URL(string: item.link) ?? URL(string: source.url)!
        let title = extracted.title.isEmpty ? item.title : extracted.title
        let language = source.language
        let sentences = SentenceSplitter.sentences(from: extracted.body, language: language)
        let reading = FuriganaEngine.reading(for: title, language: language)
        return Article(
            sourceID: source.id,
            noteKey: noteKey(from: url),
            title: title,
            titleReading: reading,
            titleMeaning: "",
            author: extracted.author.isEmpty ? (item.creator ?? source.title) : extracted.author,
            url: url.absoluteString,
            publishedAt: extracted.publishedAt ?? item.publishedAt,
            thumbnailURL: extracted.imageURL ?? item.thumbnailURL,
            sentences: sentences,
            category: category,
            isPaid: extracted.isPaid,
            isSample: false,
            bodyPath: rawHTMLPath,
            initialPercent: nil,
            currentPercent: 0,
            needsTranslation: true,
            language: language
        )
    }

    public static func applyingTranslations(_ article: Article, translations: [String: String]) -> Article {
        var copy = article
        if !copy.title.isEmpty, let value = translations[copy.title] {
            copy.titleMeaning = value
        }
        var missing = false
        for index in copy.sentences.indices {
            let key = copy.sentences[index].text
            if let value = translations[key] {
                copy.sentences[index].meaning = value
            } else if copy.sentences[index].meaning.isEmpty {
                missing = true
            }
        }
        copy.needsTranslation = missing
        return copy
    }
}

public enum ExposurePolicy {
    public static func canShow(
        settings: AppSettings,
        at date: Date = Date(),
        isFullscreen: Bool = false,
        isLowPower: Bool = false,
        isScreenLocked: Bool = false,
        isFocusMode: Bool = false
    ) -> Bool {
        if settings.isPaused(at: date) { return false }
        if isScreenLocked { return false }
        if settings.skipFullscreen && isFullscreen { return false }
        if settings.skipLowPower && isLowPower { return false }
        if settings.focusAware && isFocusMode { return false }
        if settings.isQuiet(at: date) { return false }
        return true
    }
}
