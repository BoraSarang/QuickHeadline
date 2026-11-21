import Foundation

public enum QNPaths {
    /// 이전 이름의 Application Support 폴더. 첫 실행에서 한 번만 복사한다.
    public static let legacyDirectoryName = "QuickNihongo"

    public static func appSupport() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("QuickHeadline", isDirectory: true)
        migrateLegacyDirectoryIfNeeded(base: base, destination: dir)
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return dir
    }

    private static func migrateLegacyDirectoryIfNeeded(base: URL, destination: URL) {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: destination.path) else { return }
        let legacy = base.appendingPathComponent(legacyDirectoryName, isDirectory: true)
        guard fm.fileExists(atPath: legacy.path) else { return }
        do {
            try fm.copyItem(at: legacy, to: destination)
            try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: destination.path)
        } catch {
            // 복사 실패 시 새 데이터로 시작한다. 구 데이터는 그대로 남는다.
            NSLog("QuickHeadline MIGRATE: QuickNihongo 데이터 복사 실패 — %@", error.localizedDescription)
        }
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

    public static func save(_ data: AppDataSet, to url: URL, pretty: Bool = true) throws {
        let encoder = JSONEncoder()
        // 20MB pretty JSON은 인코딩·쓰기 비용이 크다. 앱 저장은 compact로 쓰고
        // 사람이 읽을 필요가 있을 때만 pretty를 켠다.
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        let payload = try encoder.encode(data)
        try payload.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

public enum LegacyDefaults {
    public static let suiteName = "com.borasarang.QuickNihongo"
    public static let settingsKey = "qn.settings.v2"
    public static let providersKey = "qn.translation.providers.v1"
    public static let nextExposureKey = "qn.nextExposureAt"

    public static func suite() -> UserDefaults? {
        UserDefaults(suiteName: suiteName)
    }
}

public enum SettingsStore {
    public static let key = "qh.settings.v3"

    public static func load(defaults: UserDefaults = .standard) -> AppSettings {
        if let data = defaults.data(forKey: key),
           let value = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return value
        }
        // 번들 ID가 바뀌어 새 도메인은 비어 있다. 구 도메인에서 한 번 이관한다.
        if defaults === UserDefaults.standard,
           let data = LegacyDefaults.suite()?.data(forKey: LegacyDefaults.settingsKey),
           let value = try? JSONDecoder().decode(AppSettings.self, from: data) {
            save(value, defaults: defaults)
            return value
        }
        return .default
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

    public static func load(noteKey: String) -> String? {
        guard let url = try? QNPaths.articleFile(noteKey: noteKey) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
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
        let host = url.host?.lowercased() ?? ""
        if host == "note.com" || host == "www.note.com" {
            return url.pathComponents.last ?? UUID().uuidString
        }
        // 다른 사이트는 호스트+경로로 안정적인 키를 만든다. 쿼리는 버린다.
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.query = nil
        components?.fragment = nil
        let raw = (components?.host ?? host) + (components?.path ?? url.path)
        let safe = raw
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return safe.isEmpty ? UUID().uuidString : String(safe.prefix(120))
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
        if !copy.title.isEmpty,
           let value = TranslationCache.lookup(translations, text: copy.title, language: copy.language) {
            copy.titleMeaning = value
        }
        var missing = false
        for index in copy.sentences.indices {
            let text = copy.sentences[index].text
            if let value = TranslationCache.lookup(translations, text: text, language: copy.language) {
                copy.sentences[index].meaning = value
            } else if copy.sentences[index].meaning.isEmpty {
                missing = true
            }
        }
        copy.needsTranslation = missing
        return copy
    }

    /// 영어 문장의 glossary와 제목 핵심 단어를 번역 캐시에서 채운다.
    /// 캐시에 없는 단어는 비워 두고, 다음 번역 주기에 다시 시도한다.
    public static func applyingGlossary(_ article: Article, translations: [String: String]) -> Article {
        guard article.language == .english else { return article }
        var copy = article
        let titleTerms = GlossaryBuilder.candidates(in: copy.title).compactMap { term -> String? in
            guard let meaning = TranslationCache.glossaryLookup(translations, term: term),
                  !meaning.isEmpty else { return nil }
            return "\(term) \(meaning)"
        }
        copy.titleReading = titleTerms.joined(separator: " · ")
        for index in copy.sentences.indices {
            let text = copy.sentences[index].text
            let entries = GlossaryBuilder.candidates(in: text).compactMap { term -> GlossaryEntry? in
                guard let meaning = TranslationCache.glossaryLookup(translations, term: term),
                      !meaning.isEmpty else { return nil }
                return GlossaryEntry(term: term, meaning: meaning)
            }
            copy.sentences[index].glossary = entries
        }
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
