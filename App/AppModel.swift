import Foundation
import SwiftUI
import AppKit
import QuickHeadlineCore

enum SidebarSection: String, CaseIterable, Identifiable {
    case feed
    case allArticles
    case collection

    var id: String { rawValue }

    var title: String {
        switch self {
        case .feed: return L("새 소식")
        case .allArticles: return L("전체 글")
        case .collection: return L("글자 도감")
        }
    }

    var symbol: String {
        switch self {
        case .feed: return "sparkles"
        case .allArticles: return "text.book.closed"
        case .collection: return "character.book.closed"
        }
    }
}

/// Pages shown in the separate Settings window (⌘,).
enum SettingsPage: String, CaseIterable, Identifiable {
    case general, exposure, categories, reading, collection, sources

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L("일반")
        case .exposure: return L("노출")
        case .categories: return L("카테고리")
        case .reading: return L("읽기")
        case .collection: return L("수집")
        case .sources: return L("소스")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .exposure: return "rectangle.on.rectangle"
        case .categories: return "square.grid.2x2"
        case .reading: return "textformat"
        case .collection: return "arrow.down.circle"
        case .sources: return "dot.radiowaves.left.and.right"
        }
    }
}

struct QNToast: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var detail: String?
}

enum RecordReason {
    case playback
    case sentence
    case wordTap
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    // MARK: - Published state

    @Published var data: AppDataSet {
        didSet { scheduleSave() }
    }

    @Published var settings: AppSettings {
        didSet { settingsChanged() }
    }

    @Published var section: SidebarSection = .feed
    @Published var settingsPage: SettingsPage = .exposure
    @Published var showingUnreadOnly = true
    @Published var selectedCategory: String?
    @Published var readingArticleID: UUID?
    @Published var isCollecting = false
    @Published var lastError: String?
    @Published var lastErrorCode: String?
    @Published var translationAvailable = true
    @Published var translationProviders: TranslationProviderSettings {
        didSet { TranslationProviderStore.save(translationProviders) }
    }
    @Published var isTranslating = false
    @Published var toast: QNToast?
    @Published var recentlyNewCharacters: Set<String> = []
    @Published var nextCollectAt: Date?
    @Published var knownRevision = 0
    @Published var showingAddSource = false
    @Published var showingDebugPanel = false

    // MARK: - Services

    let translator: TranslationService
    let speech: SpeechService
    let focusMonitor = FocusMonitor()
    lazy var scheduler = ExposureScheduler(model: self)

    private let providerClient = TranslationProviderClient()
    private let client = NoteClient()
    private var saveTask: Task<Void, Never>?
    private var collectTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var translatingCount = 0
    private var lastRefreshAttempt: Date?
    private var lastCategories: String = ""
    private var lastCollectInterval: Int = 30
    private var overallCache: (revision: Int, articleCount: Int, collected: Int, known: Int, percent: Double)?

    var openWindowAction: OpenWindowAction?

    // MARK: - Init

    init() {
        let loadedSettings = SettingsStore.load()
        let loadedProviders = TranslationProviderStore.load()
        var loadedData = JSONStore.load(from: (try? QNPaths.dataFile()) ?? URL(fileURLWithPath: "/dev/null"))

        if loadedData.articles.isEmpty {
            loadedData.articles = SampleContent.makeArticles()
        }
        if loadedData.sources.isEmpty {
            loadedData.sources = SeedSources.defaultSources()
        } else {
            // Merge categories introduced by a later app version.
            let existing = Set(loadedData.sources.map(\.url))
            for source in SeedSources.defaultSources() where !existing.contains(source.url) {
                loadedData.sources.append(source)
            }
        }

        if loadedData.knownCharacters.isEmpty {
            for kana in ReadingModel.seededHiragana(level: 1) {
                loadedData.knownCharacters[kana] = KnownCharacter(character: kana, firstSeenAt: Date())
            }
        }

        // Nothing is collected before onboarding finishes.
        if !loadedSettings.hasOnboarded {
            for index in loadedData.sources.indices {
                loadedData.sources[index].isEnabled = false
            }
        }

        self.settings = loadedSettings
        self.data = loadedData
        self.translationProviders = loadedProviders
        self.translator = TranslationService()
        self.speech = SpeechService()
        self.lastCategories = ContentLanguage.allCases
            .map { loadedSettings.categories(for: $0).joined(separator: ",") }
            .joined(separator: "|")
        self.lastCollectInterval = loadedSettings.collectIntervalMinutes

        configureSpeechCallbacks()
        bootstrap()
    }

    private func bootstrap() {
        DebugLogger.info("APP", "QuickHeadline \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0") 시작")
        if speech.availableVoices.isEmpty {
            DebugLogger.warn("AUDIO", "일본어 음성을 찾지 못했어요", code: "E-MACOS-AUDIO-0301")
        }
        focusMonitor.startPolling()
        scheduler.start()

        if settings.hasOnboarded {
            syncSources()
            let last = lastCollectedAt
            let interval = TimeInterval(max(5, settings.collectIntervalMinutes) * 60)
            if let last, Date().timeIntervalSince(last) < interval {
                scheduleNextCollection(after: interval - Date().timeIntervalSince(last))
            } else {
                scheduleNextCollection(after: 4)
            }
        }

        Task { [weak self] in
            guard let self else { return }
            await translator.seedCache(data.translations)
            if translationProviders.active?.type == .appleFM {
                var available = true
                for language in settings.enabledLanguages {
                    if await translator.isAvailable(for: language) == false {
                        available = false
                        DebugLogger.warn("MODEL", "\(language.rawValue)→ko 번역 언어팩을 사용할 수 없어요", code: "E-MACOS-MODEL-0501")
                    }
                }
                self.translationAvailable = available
            } else {
                self.translationAvailable = true
            }
            if translationAvailable && settings.hasOnboarded {
                await translatePending(limit: 4)
            }
        }

        if settings.hasOnboarded {
            saveNow()
        }
    }

    private func configureSpeechCallbacks() {
        speech.onSentenceStarted = { [weak self] sentence, articleID in
            self?.handleSentenceStarted(sentence, articleID: articleID)
        }
    }

    // MARK: - Derived content

    /// 현재 탭의 언어에 속한 글만 노출한다. 수집은 두 언어 모두 유지한다.
    var articles: [Article] {
        data.sortedArticles.filter { $0.language == settings.selectedLanguage }
    }

    var readingArticle: Article? {
        guard let id = readingArticleID else { return nil }
        return article(with: id)
    }

    var knownSet: Set<String> { Set(data.knownCharacters.keys) }

    var openedArticleIDs: Set<UUID> {
        Set(data.exposures.filter(\.clicked).map(\.articleID))
    }

    var unreadCount: Int {
        let opened = openedArticleIDs
        return articles.filter { !opened.contains($0.id) }.count
    }

    var currentFeedArticles: [Article] {
        var pool = articles
        if let category = selectedCategory {
            pool = pool.filter { $0.category == category }
        }
        if showingUnreadOnly {
            let opened = openedArticleIDs
            pool = pool.filter { !opened.contains($0.id) }
        }
        return pool
    }

    var sourceCategories: [String] { settings.categories(for: settings.selectedLanguage) }

    var enabledSources: [Source] {
        let enabledLanguages = Set(settings.enabledLanguages)
        return data.sources.filter { source in
            source.isEnabled
                && enabledLanguages.contains(source.language)
                && settings.categories(for: source.language).contains(source.category)
        }
    }

    /// 설정에서 켠 언어 중 실제로 사용할 수 있는 목록. 최소 1개는 남긴다.
    var availableLanguages: [ContentLanguage] {
        let enabled = ContentLanguage.allCases.filter { settings.enabledLanguages.contains($0) }
        return enabled.isEmpty ? [settings.selectedLanguage] : enabled
    }

    func setSelectedLanguage(_ language: ContentLanguage) {
        guard settings.selectedLanguage != language else { return }
        updateSettings { $0.selectedLanguage = language }
        selectedCategory = nil
        readingArticleID = nil
        Task { await refresh(force: false) }
    }

    var lastCollectedAt: Date? {
        data.sources.compactMap(\.lastFetchedAt).max()
    }

    var todayStats: DailyStat {
        data.dailyStats[QNDate.dayKey()] ?? DailyStat(dateKey: QNDate.dayKey())
    }

    var todayExposureCount: Int {
        data.exposures.filter { Calendar.current.isDateInToday($0.shownAt) }.count
    }

    var todayClickedCount: Int {
        data.exposures.filter { $0.clicked && Calendar.current.isDateInToday($0.shownAt) }.count
    }

    var knownCharacterCount: Int { data.knownCharacters.count }

    var knownHiraganaCount: Int {
        let known = knownSet
        return ReadingModel.hiragana.filter { known.contains($0) }.count
    }

    var knownKanji: [KnownCharacter] {
        data.knownCharacters.values
            .filter { $0.character.count == 1 && isKanji($0.character) }
            .sorted { $0.firstSeenAt > $1.firstSeenAt }
    }

    var knownKatakanaCount: Int {
        let known = knownSet
        return ReadingModel.hiragana.map(katakana).filter { known.contains($0) }.count
    }

    var recentWordTaps: [WordTap] {
        data.wordTaps.sorted { $0.tappedAt > $1.tappedAt }
    }

    var topCategory: String {
        let counts = categoryCounts
        return counts.max { $0.value < $1.value }?.key ?? "—"
    }

    var categoryCounts: [String: Int] {
        var counts: [String: Int] = [:]
        for article in data.articles {
            counts[article.category, default: 0] += 1
        }
        return counts
    }

    var isPaused: Bool { settings.isPaused() }

    var isSnoozed: Bool {
        guard let until = settings.pausedUntil else { return false }
        return until > Date()
    }

    var isQuietNow: Bool { settings.isQuiet() }

    var statusText: String {
        if isSnoozed { return L("쉬는 중") }
        if settings.paused { return L("일시정지 중") }
        if isQuietNow { return L("조용한 시간") }
        if !settings.hasOnboarded { return L("준비 중") }
        return L("조용히 노출 중")
    }

    var nextExposureText: String {
        if isSnoozed, let until = settings.pausedUntil {
            return QNFormat.minutes(until.timeIntervalSinceNow)
        }
        if settings.paused { return L("쉬는 중") }
        if isQuietNow { return L("아침에 다시") }
        return QNFormat.minutes(scheduler.secondsUntilNext)
    }

    var nextCollectionText: String {
        guard let next = nextCollectAt else { return L("대기 중") }
        return QNFormat.minutes(next.timeIntervalSinceNow)
    }

    func localizedCategory(_ japanese: String) -> String {
        CategoryCatalog.label(japanese)
    }

    func article(with id: UUID) -> Article? {
        data.articles.first { $0.id == id }
    }

    func isUnread(_ article: Article) -> Bool {
        !openedArticleIDs.contains(article.id)
    }

    func percent(for article: Article) -> Double {
        ReadingModel.percent(article: article, known: knownSet)
    }

    func overall() -> (percent: Double, collected: Int, known: Int) {
        if let cache = overallCache,
           cache.revision == knownRevision,
           cache.articleCount == data.articles.count {
            return (cache.percent, cache.collected, cache.known)
        }
        var collected: Set<String> = []
        for article in data.articles {
            collected.formUnion(article.uniqueCharacters)
        }
        let known = collected.intersection(knownSet)
        let percent = collected.isEmpty ? 0 : Double(known.count) / Double(collected.count) * 100
        overallCache = (knownRevision, data.articles.count, collected.count, known.count, percent)
        return (percent, collected.count, known.count)
    }

    func categoryCount(_ category: String) -> Int {
        categoryCounts[category] ?? 0
    }

    func nextArticle(after article: Article) -> Article? {
        let sorted = data.sortedArticles
        guard let index = sorted.firstIndex(where: { $0.id == article.id }) else { return sorted.first }
        if index + 1 < sorted.count { return sorted[index + 1] }
        return nil
    }

    // MARK: - Navigation

    func open(article: Article) {
        open(articleID: article.id)
    }

    func open(articleID: UUID) {
        guard let article = article(with: articleID) else { return }
        readingArticleID = articleID
        recentlyNewCharacters.removeAll()
        if let index = data.articles.firstIndex(where: { $0.id == articleID }) {
            let current = percent(for: article)
            if data.articles[index].initialPercent == nil {
                data.articles[index].initialPercent = current
            }
            data.articles[index].currentPercent = current
        }
        recordOpen(articleID: articleID)
        DebugLogger.info("READER", "글 열기 \(article.noteKey)")
        activateMainWindow()
        section = .feed
    }

    func closeReader() {
        if let id = readingArticleID, let article = article(with: id), let index = data.articles.firstIndex(where: { $0.id == id }) {
            data.articles[index].currentPercent = percent(for: article)
        }
        readingArticleID = nil
        recentlyNewCharacters.removeAll()
    }

    func activateMainWindow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        let candidates = NSApp.windows.filter {
            !($0 is NSPanel) && $0.styleMask.contains(.titled) && $0.canBecomeMain
        }
        // The Settings scene is also a titled window; prefer the main window.
        if let window = candidates.first(where: { $0.title == "QuickHeadline" }) ?? candidates.first {
            window.makeKeyAndOrderFront(nil)
            return
        }
        openWindowAction?(id: "main")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            NSApp.windows
                .first(where: { !($0 is NSPanel) && $0.styleMask.contains(.titled) })?
                .makeKeyAndOrderFront(nil)
        }
    }

    // MARK: - Settings

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        settings = copy
    }

    private func settingsChanged() {
        SettingsStore.save(settings)
        let signature = ContentLanguage.allCases
            .map { settings.categories(for: $0).joined(separator: ",") }
            .joined(separator: "|")
        if signature != lastCategories {
            lastCategories = signature
            syncSources()
        }
        scheduler.settingsChanged()
        if settings.hasOnboarded, settings.collectIntervalMinutes != lastCollectInterval {
            lastCollectInterval = settings.collectIntervalMinutes
            scheduleNextCollection(after: TimeInterval(max(5, settings.collectIntervalMinutes) * 60))
        }
    }

    func setFocusAware(_ enabled: Bool) {
        updateSettings { $0.focusAware = enabled }
        if enabled {
            Task { await focusMonitor.requestAccessIfNeeded() }
        }
    }

    func setCategories(_ categories: [String], language: ContentLanguage? = nil) {
        let language = language ?? settings.selectedLanguage
        var unique: [String] = []
        for category in categories where !unique.contains(category) {
            unique.append(category)
        }
        updateSettings { $0.setCategories(unique, for: language) }
        syncSources()
        if settings.hasOnboarded {
            Task { await refresh(force: true) }
        }
    }

    func toggleCategory(_ category: String, language: ContentLanguage? = nil) {
        let language = language ?? settings.selectedLanguage
        let current = settings.categories(for: language)
        if current.contains(category) {
            guard current.count > 1 else { return }
            setCategories(current.filter { $0 != category }, language: language)
        } else {
            setCategories(current + [category], language: language)
        }
    }

    private func syncSources() {
        var dataset = data
        for index in dataset.sources.indices {
            let source = dataset.sources[index]
            guard isSeededDefault(source) else { continue }
            dataset.sources[index].isEnabled = settings.categories(for: source.language).contains(source.category)
        }
        data = dataset
    }

    func pause() {
        updateSettings {
            $0.paused = true
            $0.pausedUntil = nil
        }
        scheduler.didPauseOrResume()
        DebugLogger.info("EXPOSURE", "일시정지")
    }

    func resume() {
        updateSettings {
            $0.paused = false
            $0.pausedUntil = nil
        }
        scheduler.didPauseOrResume()
        DebugLogger.info("EXPOSURE", "다시 시작")
    }

    func snooze(minutes: Int = 30) {
        updateSettings {
            $0.paused = false
            $0.pausedUntil = Date().addingTimeInterval(TimeInterval(minutes * 60))
        }
        scheduler.didPauseOrResume()
        showToast(L("%d분 동안 조용히 쉴게요", minutes), detail: L("다시 시작하면 그때부터 보여드려요."))
    }

    // MARK: - Onboarding

    func completeOnboarding(
        categories: [String],
        customURLs: [String],
        intervalMinutes: Int,
        holdSeconds: Int,
        autoSpeak: Bool,
        quietHours: Bool
    ) {
        var added: [Source] = []
        for raw in customURLs {
            if let source = makeSource(from: raw, category: categories.first ?? "旅行"), !data.sources.contains(where: { $0.url == source.url }) {
                added.append(source)
            }
        }

        updateSettings {
            $0.categories = categories
            $0.intervalMinutes = intervalMinutes
            $0.holdSeconds = holdSeconds
            $0.autoSpeak = autoSpeak
            $0.quietHoursEnabled = quietHours
            $0.hasOnboarded = true
        }
        lastCategories = ContentLanguage.allCases
            .map { settings.categories(for: $0).joined(separator: ",") }
            .joined(separator: "|")

        if !added.isEmpty {
            var dataset = data
            dataset.sources.append(contentsOf: added)
            data = dataset
        }
        syncSources()
        ensureSeededCharacters()
        scheduler.resetAfterOnboarding()
        saveNow()
        showToast(L("소스를 준비했어요"), detail: L("새 글은 조용히, 3줄로 도착해요."))
        DebugLogger.info("ONBOARD", "온보딩 완료 · \(categories.joined(separator: ","))")
        Task { await refresh(force: true) }
    }

    private func ensureSeededCharacters() {
        guard data.knownCharacters.isEmpty else { return }
        var dataset = data
        for kana in ReadingModel.seededHiragana(level: max(1, settings.hiraganaLevel)) {
            dataset.knownCharacters[kana] = KnownCharacter(character: kana, firstSeenAt: Date())
        }
        data = dataset
    }

    // MARK: - Sources

    /// Returns nil on success, or a localized message on failure.
    func addSource(urlString: String, category: String? = nil) -> String? {
        guard let source = makeSource(from: urlString, category: category) else {
            return L("주소를 확인해 주세요.")
        }
        if data.sources.contains(where: { $0.url == source.url }) {
            return L("이미 추가한 소스예요.")
        }
        var dataset = data
        dataset.sources.append(source)
        data = dataset
        let language = source.language
        let target = source.category
        if !settings.categories(for: language).contains(target) {
            updateSettings { $0.setCategories(settings.categories(for: language) + [target], for: language) }
        }
        showToast(L("소스를 추가했어요"), detail: source.title)
        Task { await refresh(force: true) }
        return nil
    }

    private func makeSource(from raw: String, category: String? = nil) -> Source? {
        guard let parsed = SourceURLParser.parse(raw) else { return nil }
        let allowed = Set(SeedSources.categories(for: parsed.language).map(\.name))
        let target = category.flatMap { allowed.contains($0) ? $0 : nil } ?? parsed.suggestedCategory
        return Source(
            kind: parsed.kind,
            url: parsed.canonicalURL.absoluteString,
            title: parsed.suggestedTitle,
            category: target,
            isEnabled: true,
            language: parsed.language
        )
    }

    func toggleSource(_ source: Source) {
        // Seeded category sources follow the category picker; toggling one is
        // the same action as adding or removing its category.
        if isSeededDefault(source) {
            toggleCategory(source.category, language: source.language)
            return
        }
        guard let index = data.sources.firstIndex(where: { $0.id == source.id }) else { return }
        var dataset = data
        dataset.sources[index].isEnabled.toggle()
        data = dataset
    }

    func isSeededDefault(_ source: Source) -> Bool {
        switch source.kind {
        case .hashtag:
            guard let seeded = SeedSources.source(for: source.category, language: .japanese) else { return false }
            return seeded.url == source.url && source.title == source.category
        case .feed:
            return SeedSources.englishFeeds.contains { $0.tag == source.url && $0.name == source.title }
        default:
            return false
        }
    }

    func removeSource(_ source: Source) {
        guard !isSeededDefault(source) else { return }
        var dataset = data
        dataset.sources.removeAll { $0.id == source.id }
        data = dataset
        showToast(L("소스를 삭제했어요"), detail: source.title)
    }

    func sourceSubtitle(_ source: Source) -> String {
        switch source.kind {
        case .hashtag: return source.url.replacingOccurrences(of: "https://", with: "")
        case .creator: return L("크리에이터 RSS")
        case .magazine: return L("매거진 RSS")
        case .article: return L("개별 글")
        case .bundled: return L("번들")
        case .feed: return L("RSS 피드")
        }
    }

    // MARK: - Collection

    func scheduleNextCollection(after seconds: TimeInterval? = nil) {
        collectTask?.cancel()
        guard settings.hasOnboarded else {
            nextCollectAt = nil
            return
        }
        let delay = max(1, seconds ?? TimeInterval(max(5, settings.collectIntervalMinutes) * 60))
        nextCollectAt = Date().addingTimeInterval(delay)
        collectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    func refreshNow() {
        Task { await refresh(force: true) }
    }

    func refresh(force: Bool = false) async {
        guard settings.hasOnboarded else { return }
        guard !isCollecting else { return }
        if !force, let last = lastRefreshAttempt, Date().timeIntervalSince(last) < 10 { return }

        isCollecting = true
        lastRefreshAttempt = Date()
        lastError = nil
        lastErrorCode = nil
        defer {
            isCollecting = false
            scheduleNextCollection(after: TimeInterval(max(5, settings.collectIntervalMinutes) * 60))
        }

        let sources = enabledSources
        if sources.isEmpty {
            DebugLogger.info("SYNC", "활성 소스 없음")
            return
        }

        DebugLogger.info("SYNC", "수집 시작 · 소스 \(sources.count)개")
        var dataset = data
        var newArticles: [Article] = []
        var failure: Error?

        for source in sources {
            if Task.isCancelled { break }
            do {
                if source.kind == .article {
                    if let url = URL(string: source.url) {
                        let key = ArticleFactory.noteKey(from: url)
                        if dataset.articles.contains(where: { $0.noteKey == key }) { continue }
                    }
                    guard let url = URL(string: source.url) else { continue }
                    let fetched = try await client.fetchArticle(url: url, language: source.language)
                    let item = FeedItem(
                        title: fetched.article.title,
                        link: source.url,
                        publishedAt: fetched.article.publishedAt ?? source.addedAt,
                        summaryHTML: "",
                        thumbnailURL: fetched.article.imageURL,
                        creator: fetched.article.author
                    )
                    let article = ArticleFactory.make(
                        item: item,
                        extracted: fetched.article,
                        source: source,
                        category: source.category
                    )
                    _ = ArticleBodyCache.save(html: fetched.rawHTML, noteKey: article.noteKey)
                    newArticles.append(article)
                    if let index = dataset.sources.firstIndex(where: { $0.id == source.id }) {
                        dataset.sources[index].lastFetchedAt = Date()
                    }
                    continue
                }

                guard let parsed = SourceURLParser.parse(source.url), let rssURL = parsed.rssURL else {
                    throw NoteError.invalidURL
                }
                let feed = try await client.fetchFeed(rssURL: rssURL, etag: source.etag, language: source.language)
                if feed.notModified {
                    DebugLogger.cache("SYNC", "RSS 304 · \(source.title)")
                    if let index = dataset.sources.firstIndex(where: { $0.id == source.id }) {
                        dataset.sources[index].lastFetchedAt = Date()
                    }
                    continue
                }
                if let index = dataset.sources.firstIndex(where: { $0.id == source.id }) {
                    dataset.sources[index].etag = feed.etag ?? source.etag
                    dataset.sources[index].lastFetchedAt = Date()
                }

                let knownKeys = Set(dataset.articles.map(\.noteKey)).union(newArticles.map(\.noteKey))
                var candidates = feed.items.filter { item in
                    guard let url = URL(string: item.link) else { return false }
                    return !knownKeys.contains(ArticleFactory.noteKey(from: url))
                }
                if candidates.count > 4 {
                    candidates = Array(candidates.prefix(4))
                }

                for item in candidates {
                    do {
                        guard let url = URL(string: item.link) else { continue }
                        let fetched = try await client.fetchArticle(url: url, language: source.language)
                        let article = ArticleFactory.make(
                            item: item,
                            extracted: fetched.article,
                            source: source,
                            category: source.category
                        )
                        _ = ArticleBodyCache.save(html: fetched.rawHTML, noteKey: article.noteKey)
                        newArticles.append(article)
                        DebugLogger.cache("SYNC", "본문 캐시 · \(article.noteKey)")
                    } catch {
                        failure = failure ?? error
                        log(error, feature: "SYNC", context: item.link)
                    }
                }
            } catch {
                failure = failure ?? error
                log(error, feature: "SYNC", context: source.url)
            }
        }

        if !newArticles.isEmpty {
            dataset.articles.append(contentsOf: newArticles)
            dataset.articles = dataset.sortedArticles
            DebugLogger.info("SYNC", "새 글 \(newArticles.count)편 저장")
        }
        data = dataset
        nextCollectAt = nil

        if let failure, newArticles.isEmpty {
            lastError = friendlyMessage(failure)
            lastErrorCode = (failure as? NoteError)?.code ?? "E-MACOS-NET-0001"
        }

        if !newArticles.isEmpty {
            await translateTitles(for: newArticles)
            Task { await self.translatePending(limit: 3) }
        }

        DebugLogger.info("SYNC", "수집 완료 · 새 글 \(newArticles.count)편")
    }

    private func noteKey(from link: String) -> String? {
        guard let url = URL(string: link) else { return nil }
        return ArticleFactory.noteKey(from: url)
    }

    private func log(_ error: Error, feature: String, context: String) {
        let code = (error as? NoteError)?.code ?? "E-MACOS-NET-0001"
        DebugLogger.error(feature, "\(error.localizedDescription) · \(context)", code: code)
    }

    private func friendlyMessage(_ error: Error) -> String {
        if let note = error as? NoteError, let message = note.errorDescription {
            return message
        }
        if (error as NSError).domain == NSURLErrorDomain {
            return L("인터넷에 연결되어 있지 않아요.")
        }
        return L("글을 가져오지 못했어요. 잠시 뒤 다시 시도할게요.")
    }

    // MARK: - Translation

    /// The provider currently used for 뜻 만들기. Falls back to the first
    /// enabled provider when the selected one was disabled or removed.
    var activeTranslationProvider: TranslationProvider? {
        translationProviders.active
    }

    func setActiveProvider(_ id: String) {
        guard let index = translationProviders.providers.firstIndex(where: { $0.id == id }) else { return }
        translationProviders.providers[index].enabled = true
        translationProviders.activeID = id
        Task { await translatePending(limit: 4) }
    }

    func addProvider(_ provider: TranslationProvider) {
        translationProviders.providers.append(provider)
        translationProviders.activeID = provider.id
    }

    func updateProvider(_ provider: TranslationProvider) {
        guard let index = translationProviders.providers.firstIndex(where: { $0.id == provider.id }) else { return }
        translationProviders.providers[index] = provider
    }

    func removeProvider(id: String) {
        guard id != TranslationProvider.appleID else { return }
        let removed = translationProviders.providers.first(where: { $0.id == id })
        translationProviders.providers.removeAll { $0.id == id }
        if translationProviders.activeID == id {
            translationProviders.activeID = translationProviders.providers.first(where: \.enabled)?.id
                ?? TranslationProvider.appleID
        }
        if let secretID = removed?.secretID, !secretID.isEmpty {
            SecretStore.delete(account: secretID)
        } else {
            SecretStore.delete(account: id)
        }
    }

    func apiKey(for provider: TranslationProvider) -> String {
        guard !provider.secretID.isEmpty else { return "" }
        return SecretStore.load(account: provider.secretID) ?? ""
    }

    @discardableResult
    func saveAPIKey(_ key: String, for provider: TranslationProvider) -> Bool {
        guard !provider.secretID.isEmpty else { return false }
        return SecretStore.save(account: provider.secretID, secret: key)
    }

    func fetchModels(for provider: TranslationProvider) async -> Result<[String], Error> {
        do {
            let models = try await providerClient.fetchModels(
                provider: provider,
                apiKey: apiKey(for: provider)
            )
            return .success(models)
        } catch {
            return .failure(error)
        }
    }

    func testProvider(_ provider: TranslationProvider, language: ContentLanguage = .japanese) async -> Result<Double, Error> {
        let started = Date()
        let sample = language == .japanese
            ? "こんにちは。今日はいい天気ですね。"
            : "The morning train was quiet, and the city looked new."
        do {
            let values = try await providerClient.translate(
                [sample],
                language: language,
                provider: provider,
                apiKey: apiKey(for: provider)
            )
            guard values.first?.isEmpty == false else {
                return .failure(TranslationProviderError.emptyResponse)
            }
            return .success(Date().timeIntervalSince(started))
        } catch {
            return .failure(error)
        }
    }

    /// Routes one batch through the active provider. Apple Translation keeps
    /// its own cache; online providers rely on `data.translations` as cache.
    private func translateTexts(_ texts: [String], language: ContentLanguage) async -> [String: String] {
        guard let provider = translationProviders.active else { return [:] }
        switch provider.type {
        case .appleFM:
            guard await translator.isAvailable(for: language) else {
                translationAvailable = false
                return [:]
            }
            translationAvailable = true
            return await translator.translateBatch(texts, language: language, limit: texts.count)
        case .ollama, .openAICompatible:
            translationAvailable = true
            let pending = texts.filter {
                TranslationCache.lookup(data.translations, text: $0, language: language) == nil
            }
            var out: [String: String] = [:]
            for key in texts {
                if let value = TranslationCache.lookup(data.translations, text: key, language: language) {
                    out[key] = value
                }
            }
            guard !pending.isEmpty else { return out }
            do {
                let values = try await providerClient.translate(
                    pending,
                    language: language,
                    provider: provider,
                    apiKey: apiKey(for: provider)
                )
                for (index, key) in pending.enumerated() where index < values.count {
                    out[key] = values[index]
                }
                return out
            } catch {
                DebugLogger.error(
                    "MODEL",
                    "번역 프로바이더 실패 · \(provider.name) · \(error.localizedDescription)",
                    code: (error as? TranslationProviderError)?.code ?? "E-MACOS-MODEL-0502"
                )
                lastError = error.localizedDescription
                return out
            }
        }
    }

    private func storeTranslations(_ result: [String: String], language: ContentLanguage) {
        for (source, value) in result where !source.isEmpty && !value.isEmpty {
            data.translations[TranslationCache.key(source, language: language)] = value
        }
    }

    private func translateTitles(for articles: [Article]) async {
        guard translationAvailable, !articles.isEmpty else { return }
        for language in ContentLanguage.allCases {
            let group = articles.filter { $0.language == language }
            let pending = group.filter {
                TranslationCache.lookup(data.translations, text: $0.title, language: language) == nil
            }
            guard !pending.isEmpty else { continue }
            let result = await translateTexts(pending.map(\.title), language: language)
            storeTranslations(result, language: language)
            for article in pending {
                guard let value = result[article.title],
                      let index = data.articles.firstIndex(where: { $0.id == article.id }) else { continue }
                data.articles[index].titleMeaning = value
            }
        }
    }

    func translatePending(limit: Int = 6) async {
        beginTranslating()
        defer { endTranslating() }
        if translationProviders.active?.type == .appleFM {
            let languages = Set(data.articles.prefix(limit).map(\.language))
            for language in languages {
                guard await translator.isAvailable(for: language) else {
                    translationAvailable = false
                    return
                }
            }
        }
        translationAvailable = true
        let pending = data.articles
            .filter { $0.needsTranslation || $0.titleMeaning.isEmpty }
            .prefix(limit)
        guard !pending.isEmpty else { return }

        for article in pending {
            let language = article.language
            var texts = [article.title] + article.sentences.map(\.text)
            texts = texts.filter {
                TranslationCache.lookup(data.translations, text: $0, language: language) == nil
            }
            if !texts.isEmpty {
                let result = await translateTexts(texts, language: language)
                if !result.isEmpty {
                    storeTranslations(result, language: language)
                }
            }
            // 영어 3줄의 가운데 줄 — 문장당 최대 3단어, 캐시 우선.
            if language == .english {
                let terms = Set(article.sentences.flatMap { GlossaryBuilder.candidates(in: $0.text) })
                let missing = terms.filter {
                    TranslationCache.lookup(data.translations, text: $0, language: .english) == nil
                }
                if !missing.isEmpty {
                    let glossary = await translateTexts(Array(missing), language: .english)
                    storeTranslations(glossary, language: .english)
                }
            }
            if let index = data.articles.firstIndex(where: { $0.id == article.id }) {
                var updated = ArticleFactory.applyingTranslations(
                    data.articles[index],
                    translations: data.translations
                )
                updated = ArticleFactory.applyingGlossary(updated, translations: data.translations)
                data.articles[index] = updated
            }
        }
        DebugLogger.info("MODEL", "번역 캐시 \(data.translations.count)개")
    }

    /// Discards cached meanings and rebuilds the library with the active
    /// provider. Pass a language to retranslate only that tab.
    func retranslateAll(language: ContentLanguage? = nil) async {
        beginTranslating()
        defer { endTranslating() }
        if let language {
            let prefix = "\(language.rawValue)|"
            data.translations = data.translations.filter { !$0.key.hasPrefix(prefix) }
            if language == .japanese {
                // v1의 접두사 없는 키는 모두 일본어 캐시였다.
                data.translations = data.translations.filter { $0.key.contains("|") }
            }
        } else {
            data.translations = [:]
        }
        await translator.clearCache()
        for index in data.articles.indices {
            guard language == nil || data.articles[index].language == language else { continue }
            data.articles[index].titleMeaning = ""
            data.articles[index].needsTranslation = true
            for sentence in data.articles[index].sentences.indices {
                data.articles[index].sentences[sentence].meaning = ""
                data.articles[index].sentences[sentence].glossary = []
            }
        }
        scheduleSave()

        var guardCount = 0
        while guardCount < 200 {
            let pending = data.articles.filter {
                (language == nil || $0.language == language)
                    && ($0.needsTranslation || $0.titleMeaning.isEmpty)
            }
            guard !pending.isEmpty else { break }
            let before = data.translations.count
            await translatePending(limit: 4)
            guard data.translations.count > before else { break }
            guardCount += 1
        }
        let remaining = data.articles.filter {
            (language == nil || $0.language == language)
                && ($0.needsTranslation || $0.titleMeaning.isEmpty)
        }.count
        DebugLogger.info("MODEL", "다시 번역 · \(language?.rawValue ?? "all") · 남은 글 \(remaining)편")
    }

    private func beginTranslating() {
        translatingCount += 1
        isTranslating = true
    }

    private func endTranslating() {
        translatingCount = max(0, translatingCount - 1)
        isTranslating = translatingCount > 0
    }

    // MARK: - Exposure bookkeeping

    func nextArticleForExposure() -> Article? {
        let language = settings.selectedLanguage
        let categories = settings.categories(for: language)
        let pool = data.sortedArticles.filter { $0.language == language && categories.contains($0.category) }
        let candidates = pool.isEmpty ? data.sortedArticles.filter { $0.language == language } : pool
        guard !candidates.isEmpty else { return nil }
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        let recent = Set(data.exposures.filter { $0.shownAt > cutoff }.map(\.articleID))
        return candidates.first(where: { !recent.contains($0.id) })
    }

    @discardableResult
    func recordFloatingShown(article: Article) -> UUID {
        let event = ExposureEvent(articleID: article.id, shownAt: Date(), surface: .floating)
        var dataset = data
        dataset.exposures.append(event)
        let key = QNDate.dayKey()
        var stat = dataset.dailyStats[key] ?? DailyStat(dateKey: key)
        stat.floatingsShown += 1
        stat.topCategory = article.category
        dataset.dailyStats[key] = stat
        data = dataset
        DebugLogger.info("EXPOSURE", "플로팅 표시 · \(article.noteKey)")
        return event.id
    }

    func recordFloatingDismissed(exposureID: UUID, clicked: Bool) {
        guard let index = data.exposures.firstIndex(where: { $0.id == exposureID }) else { return }
        var dataset = data
        dataset.exposures[index].dismissedAt = Date()
        dataset.exposures[index].clicked = clicked
        data = dataset
    }

    func recordFloatingClicked(exposureID: UUID) {
        recordFloatingDismissed(exposureID: exposureID, clicked: true)
    }

    private func recordOpen(articleID: UUID) {
        let already = data.exposures.contains { $0.articleID == articleID && $0.clicked }
        guard !already else { return }
        var dataset = data
        dataset.exposures.append(
            ExposureEvent(articleID: articleID, shownAt: Date(), dismissedAt: Date(), clicked: true, surface: .manual)
        )
        data = dataset
    }

    func autoReadFloatingTitle(_ article: Article) {
        guard settings.autoSpeak else { return }
        recordCharacters(from: article.title, articleID: article.id, reason: .playback)
        speech.speakText(
            article.title,
            rateFactor: settings.speechRate,
            voiceIdentifier: settings.voiceIdentifier(for: article.language)
        )
    }

    // MARK: - Character recording

    @discardableResult
    func recordCharacters(from text: String, articleID: UUID?, reason: RecordReason) -> [String] {
        // 영어는 글자 도감을 쓰지 않는다. 읽은 문장 수만 기록한다.
        if let articleID,
           let article = data.articles.first(where: { $0.id == articleID }),
           !article.language.usesCharacterCoverage {
            if reason == .sentence {
                var dataset = data
                let key = QNDate.dayKey()
                var stat = dataset.dailyStats[key] ?? DailyStat(dateKey: key)
                stat.sentencesRead += 1
                stat.topCategory = article.category
                dataset.dailyStats[key] = stat
                data = dataset
            }
            return []
        }
        let chars = ReadingModel.uniqueCharacters(in: text)
        guard !chars.isEmpty else { return [] }
        var dataset = data
        var added: [String] = []

        for character in chars {
            if var existing = dataset.knownCharacters[character] {
                existing.count += 1
                dataset.knownCharacters[character] = existing
            } else {
                dataset.knownCharacters[character] = KnownCharacter(
                    character: character,
                    firstSeenAt: Date(),
                    sourceArticleID: articleID
                )
                added.append(character)
            }
        }

        if let articleID, let article = dataset.articles.first(where: { $0.id == articleID }) {
            let key = QNDate.dayKey()
            var stat = dataset.dailyStats[key] ?? DailyStat(dateKey: key)
            if reason == .sentence {
                stat.sentencesRead += 1
            }
            stat.newChars += added.count
            stat.topCategory = article.category
            dataset.dailyStats[key] = stat
            if let index = dataset.articles.firstIndex(where: { $0.id == articleID }) {
                let known = Set(dataset.knownCharacters.keys)
                dataset.articles[index].currentPercent = ReadingModel.percent(
                    article: dataset.articles[index],
                    known: known
                )
            }
        }

        data = dataset
        knownRevision += 1
        overallCache = nil

        if !added.isEmpty {
            recentlyNewCharacters.formUnion(added)
            let sample = added.prefix(4).joined(separator: "·")
            showToast(
                L("%@를 만났어요", sample),
                detail: L("점수는 없어요. 읽으면서 자동으로 담겼어요.")
            )
        }
        return added
    }

    func handleSentenceStarted(_ sentence: Sentence, articleID: UUID) {
        recordCharacters(from: sentence.text, articleID: articleID, reason: .sentence)
    }

    func speakTitle(_ article: Article) {
        recordCharacters(from: article.title, articleID: article.id, reason: .playback)
        speech.speakText(
            article.title,
            rateFactor: settings.speechRate,
            voiceIdentifier: settings.voiceIdentifier(for: article.language)
        )
    }

    func playArticle(_ article: Article, from sentence: Sentence? = nil) {
        let sentences: [Sentence]
        if let sentence {
            sentences = [sentence]
        } else {
            sentences = article.sentences
        }
        speech.play(
            sentences: sentences,
            articleID: article.id,
            rateFactor: settings.speechRate,
            voiceIdentifier: settings.voiceIdentifier(for: article.language)
        )
    }

    func saveWordTap(articleID: UUID, token: Token, reading: String, meaning: String) {
        let language = data.articles.first(where: { $0.id == articleID })?.language ?? settings.selectedLanguage
        let tap = WordTap(
            word: token.surface,
            reading: reading,
            meaning: meaning,
            articleID: articleID,
            language: language
        )
        var dataset = data
        dataset.wordTaps.append(tap)
        data = dataset
        showToast(L("단어장에 담았어요"), detail: language.usesFurigana ? "\(token.surface) · \(reading)" : token.surface)
    }

    func tokenMeaning(_ token: Token, articleID: UUID) async -> String {
        let language = data.articles.first(where: { $0.id == articleID })?.language ?? settings.selectedLanguage
        if language.usesFurigana, let meaning = MiniDictionary.meaning(for: token) {
            return meaning
        }
        if let cached = TranslationCache.lookup(data.translations, text: token.surface, language: language) {
            return cached
        }
        if let translated = await translator.translate(token.surface, language: language) {
            data.translations[TranslationCache.key(token.surface, language: language)] = translated
            return translated
        }
        return L("뜻 준비 중")
    }

    func tokenReading(_ token: Token) -> String {
        MiniDictionary.reading(for: token)
    }

    // MARK: - Toast

    func showToast(_ title: String, detail: String? = nil, duration: TimeInterval = 3.6) {
        toastTask?.cancel()
        toast = QNToast(title: title, detail: detail)
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    // MARK: - Cache & persistence

    func clearBodyCache() {
        ArticleBodyCache.clear()
        showToast(L("본문 캐시를 비웠어요"), detail: L("모은 글과 글자는 그대로예요."))
        DebugLogger.cache("CACHE", "본문 캐시 비우기")
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        guard let url = try? QNPaths.dataFile() else { return }
        do {
            try JSONStore.save(data, to: url)
            SettingsStore.save(settings)
        } catch {
            DebugLogger.error("STORE", "데이터 저장 실패 · \(error.localizedDescription)", code: "E-MACOS-STORE-0601")
        }
    }

    // MARK: - Helpers

    private func isKanji(_ text: String) -> Bool {
        guard let scalar = text.unicodeScalars.first else { return false }
        return (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value)
    }

    private func katakana(_ hiragana: String) -> String {
        guard let scalar = hiragana.unicodeScalars.first,
              scalar.value >= 0x3041, scalar.value <= 0x3096,
              let converted = UnicodeScalar(scalar.value + 0x60) else { return hiragana }
        return String(Character(converted))
    }
}
