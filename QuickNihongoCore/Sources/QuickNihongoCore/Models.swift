import Foundation

// MARK: - Content

public struct Source: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case creator, magazine, hashtag, article, bundled
    }

    public var id: UUID
    public var kind: Kind
    public var url: String
    public var title: String
    public var category: String
    public var addedAt: Date
    public var lastFetchedAt: Date?
    public var etag: String?
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(),
        kind: Kind,
        url: String,
        title: String,
        category: String,
        addedAt: Date = Date(),
        lastFetchedAt: Date? = nil,
        etag: String? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.url = url
        self.title = title
        self.category = category
        self.addedAt = addedAt
        self.lastFetchedAt = lastFetchedAt
        self.etag = etag
        self.isEnabled = isEnabled
    }
}

public struct Token: Codable, Hashable, Sendable, Identifiable {
    public var id: String { surface + "|" + reading }
    public var surface: String
    public var reading: String
    public var meaning: String?

    public init(surface: String, reading: String, meaning: String? = nil) {
        self.surface = surface
        self.reading = reading
        self.meaning = meaning
    }
}

public struct Sentence: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var index: Int
    public var text: String
    public var reading: String
    public var meaning: String
    public var tokens: [Token]

    public init(
        id: UUID = UUID(),
        index: Int,
        text: String,
        reading: String,
        meaning: String,
        tokens: [Token] = []
    ) {
        self.id = id
        self.index = index
        self.text = text
        self.reading = reading
        self.meaning = meaning
        self.tokens = tokens
    }
}

public struct Article: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var sourceID: UUID?
    public var noteKey: String
    public var title: String
    public var titleReading: String
    public var titleMeaning: String
    public var author: String
    public var url: String
    public var publishedAt: Date
    public var thumbnailURL: String?
    public var sentences: [Sentence]
    public var category: String
    public var isPaid: Bool
    public var isSample: Bool
    public var fetchedAt: Date
    public var bodyPath: String?
    public var initialPercent: Double?
    public var currentPercent: Double
    public var needsTranslation: Bool

    public init(
        id: UUID = UUID(),
        sourceID: UUID? = nil,
        noteKey: String,
        title: String,
        titleReading: String,
        titleMeaning: String,
        author: String,
        url: String,
        publishedAt: Date,
        thumbnailURL: String? = nil,
        sentences: [Sentence],
        category: String,
        isPaid: Bool = false,
        isSample: Bool = false,
        fetchedAt: Date = Date(),
        bodyPath: String? = nil,
        initialPercent: Double? = nil,
        currentPercent: Double = 0,
        needsTranslation: Bool = false
    ) {
        self.id = id
        self.sourceID = sourceID
        self.noteKey = noteKey
        self.title = title
        self.titleReading = titleReading
        self.titleMeaning = titleMeaning
        self.author = author
        self.url = url
        self.publishedAt = publishedAt
        self.thumbnailURL = thumbnailURL
        self.sentences = sentences
        self.category = category
        self.isPaid = isPaid
        self.isSample = isSample
        self.fetchedAt = fetchedAt
        self.bodyPath = bodyPath
        self.initialPercent = initialPercent
        self.currentPercent = currentPercent
        self.needsTranslation = needsTranslation
    }

    public var uniqueCharacters: Set<String> {
        ReadingModel.uniqueCharacters(in: title + "。" + sentences.map(\.text).joined(separator: "。"))
    }

    public var readingMinutes: Int {
        max(1, Int((Double(sentences.reduce(0) { $0 + $1.text.count }) / 420.0).rounded(.up)))
    }

    public var displayPercent: Double {
        currentPercent
    }
}

public struct KnownCharacter: Codable, Hashable, Sendable {
    public var character: String
    public var firstSeenAt: Date
    public var sourceArticleID: UUID?
    public var count: Int

    public init(character: String, firstSeenAt: Date = Date(), sourceArticleID: UUID? = nil, count: Int = 1) {
        self.character = character
        self.firstSeenAt = firstSeenAt
        self.sourceArticleID = sourceArticleID
        self.count = count
    }
}

public struct WordTap: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var word: String
    public var reading: String
    public var meaning: String
    public var articleID: UUID
    public var tappedAt: Date

    public init(id: UUID = UUID(), word: String, reading: String, meaning: String, articleID: UUID, tappedAt: Date = Date()) {
        self.id = id
        self.word = word
        self.reading = reading
        self.meaning = meaning
        self.articleID = articleID
        self.tappedAt = tappedAt
    }
}

public struct ExposureEvent: Codable, Identifiable, Hashable, Sendable {
    public enum Surface: String, Codable, Sendable { case floating, menubar, manual }

    public var id: UUID
    public var articleID: UUID
    public var shownAt: Date
    public var dismissedAt: Date?
    public var clicked: Bool
    public var surface: Surface

    public init(id: UUID = UUID(), articleID: UUID, shownAt: Date = Date(), dismissedAt: Date? = nil, clicked: Bool = false, surface: Surface = .floating) {
        self.id = id
        self.articleID = articleID
        self.shownAt = shownAt
        self.dismissedAt = dismissedAt
        self.clicked = clicked
        self.surface = surface
    }
}

public struct DailyStat: Codable, Hashable, Sendable {
    public var dateKey: String
    public var sentencesRead: Int
    public var newChars: Int
    public var topCategory: String
    public var floatingsShown: Int

    public init(dateKey: String, sentencesRead: Int = 0, newChars: Int = 0, topCategory: String = "—", floatingsShown: Int = 0) {
        self.dateKey = dateKey
        self.sentencesRead = sentencesRead
        self.newChars = newChars
        self.topCategory = topCategory
        self.floatingsShown = floatingsShown
    }
}

// MARK: - Persisted file

public struct AppDataSet: Codable, Sendable {
    public var version: Int
    public var articles: [Article]
    public var sources: [Source]
    public var knownCharacters: [String: KnownCharacter]
    public var wordTaps: [WordTap]
    public var exposures: [ExposureEvent]
    public var dailyStats: [String: DailyStat]
    public var translations: [String: String]

    public init(
        version: Int = 1,
        articles: [Article] = [],
        sources: [Source] = [],
        knownCharacters: [String: KnownCharacter] = [:],
        wordTaps: [WordTap] = [],
        exposures: [ExposureEvent] = [],
        dailyStats: [String: DailyStat] = [:],
        translations: [String: String] = [:]
    ) {
        self.version = version
        self.articles = articles
        self.sources = sources
        self.knownCharacters = knownCharacters
        self.wordTaps = wordTaps
        self.exposures = exposures
        self.dailyStats = dailyStats
        self.translations = translations
    }

    public static let empty = AppDataSet()

    public var sortedArticles: [Article] {
        articles.sorted { $0.publishedAt > $1.publishedAt }
    }
}

// MARK: - Settings

public struct AppSettings: Codable, Equatable, Sendable {
    public var intervalMinutes: Int
    public var holdSeconds: Int
    public var showFurigana: Bool
    public var showPronunciation: Bool
    public var showMeaning: Bool
    public var autoSpeak: Bool
    public var speechRate: Double
    public var voiceIdentifier: String?
    public var quietHoursEnabled: Bool
    public var quietStartHour: Int
    public var quietEndHour: Int
    public var categories: [String]
    public var paused: Bool
    public var pausedUntil: Date?
    public var floatingCorner: String
    public var skipFullscreen: Bool
    public var skipLowPower: Bool
    public var focusAware: Bool
    public var collectIntervalMinutes: Int
    public var hasOnboarded: Bool
    public var hiraganaLevel: Int
    public var reduceMotion: Bool

    public init(
        intervalMinutes: Int = 30,
        holdSeconds: Int = 12,
        showFurigana: Bool = true,
        showPronunciation: Bool = true,
        showMeaning: Bool = true,
        autoSpeak: Bool = true,
        speechRate: Double = 0.7,
        voiceIdentifier: String? = nil,
        quietHoursEnabled: Bool = true,
        quietStartHour: Int = 22,
        quietEndHour: Int = 8,
        categories: [String] = ["旅行", "暮らし", "食べ物"],
        paused: Bool = false,
        pausedUntil: Date? = nil,
        floatingCorner: String = "topRight",
        skipFullscreen: Bool = true,
        skipLowPower: Bool = true,
        focusAware: Bool = false,
        collectIntervalMinutes: Int = 30,
        hasOnboarded: Bool = false,
        hiraganaLevel: Int = 18,
        reduceMotion: Bool = false
    ) {
        self.intervalMinutes = intervalMinutes
        self.holdSeconds = holdSeconds
        self.showFurigana = showFurigana
        self.showPronunciation = showPronunciation
        self.showMeaning = showMeaning
        self.autoSpeak = autoSpeak
        self.speechRate = speechRate
        self.voiceIdentifier = voiceIdentifier
        self.quietHoursEnabled = quietHoursEnabled
        self.quietStartHour = quietStartHour
        self.quietEndHour = quietEndHour
        self.categories = categories
        self.paused = paused
        self.pausedUntil = pausedUntil
        self.floatingCorner = floatingCorner
        self.skipFullscreen = skipFullscreen
        self.skipLowPower = skipLowPower
        self.focusAware = focusAware
        self.collectIntervalMinutes = collectIntervalMinutes
        self.hasOnboarded = hasOnboarded
        self.hiraganaLevel = hiraganaLevel
        self.reduceMotion = reduceMotion
    }

    public static let `default` = AppSettings()

    public var interval: TimeInterval { TimeInterval(max(5, intervalMinutes) * 60) }
    public var hold: TimeInterval { TimeInterval(min(max(4, holdSeconds), 60)) }

    public func isPaused(at date: Date = Date()) -> Bool {
        if paused { return true }
        if let pausedUntil, pausedUntil > date { return true }
        return false
    }

    public func isQuiet(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard quietHoursEnabled else { return false }
        let hour = calendar.component(.hour, from: date)
        if quietStartHour == quietEndHour { return false }
        if quietStartHour < quietEndHour {
            return hour >= quietStartHour && hour < quietEndHour
        }
        return hour >= quietStartHour || hour < quietEndHour
    }
}

// MARK: - Helpers

public enum QNDate {
    public static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    public static func dayKey(_ date: Date = Date()) -> String {
        dayKeyFormatter.string(from: date)
    }
}
