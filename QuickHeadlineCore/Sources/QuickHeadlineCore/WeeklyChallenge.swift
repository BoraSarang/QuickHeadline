import Foundation

// MARK: - Theme

/// A week's small collection: one theme, three boards. The boards use the same
/// material shapes as the 短編集, so the games themselves need no new rules.
public struct WeeklyTheme: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var steps: [CuratedBoard]

    public init(id: String, title: String, subtitle: String, steps: [CuratedBoard]) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.steps = steps
    }
}

// MARK: - Challenge

public struct WeeklyChallenge: Identifiable, Hashable, Sendable {
    public var weekKey: String
    public var theme: WeeklyTheme

    public var id: String { bookmarkID }

    public var steps: [CuratedBoard] { theme.steps }

    public var stepCount: Int { steps.count }

    /// Week-specific id, so clearing 「旅」 this week does not clear it next
    /// time the theme comes around.
    public func stepID(_ index: Int) -> String {
        "w-\(weekKey)-\(theme.id)-\(index)"
    }

    public var bookmarkID: String {
        WeeklyCatalog.bookmarkID(weekKey: weekKey, theme: theme)
    }

    public func completedCount(cleared: Set<String>) -> Int {
        steps.indices.filter { cleared.contains(stepID($0)) }.count
    }

    public func isComplete(cleared: Set<String>) -> Bool {
        !steps.isEmpty && steps.indices.allSatisfy { cleared.contains(stepID($0)) }
    }

    public func nextStepIndex(cleared: Set<String>) -> Int? {
        steps.indices.first { !cleared.contains(stepID($0)) }
    }
}

// MARK: - Collected bookmark

public struct CollectedBookmark: Identifiable, Hashable, Sendable {
    public var weekKey: String
    public var theme: WeeklyTheme
    public var weekStart: Date?

    public var id: String {
        WeeklyCatalog.bookmarkID(weekKey: weekKey, theme: theme)
    }

    public init(weekKey: String, theme: WeeklyTheme, weekStart: Date?) {
        self.weekKey = weekKey
        self.theme = theme
        self.weekStart = weekStart
    }
}

// MARK: - Catalog

public enum WeeklyCatalog {
    public static let themes: [WeeklyTheme] = [
        travelTheme,
        foodTheme,
        natureTheme,
        wordTheme,
        nightTheme,
        memoryTheme
    ]

    /// Monday-based ISO week. Time zone is the reader's, so the week turns over
    /// at local midnight rather than UTC.
    public static var isoCalendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }

    public static func challenge(for date: Date) -> WeeklyChallenge {
        challenge(for: date, calendar: isoCalendar)
    }

    public static func challenge(for date: Date, calendar: Calendar) -> WeeklyChallenge {
        let key = weekKey(for: date, calendar: calendar)
        let index = weekIndex(for: date, calendar: calendar)
        let slot = ((index % themes.count) + themes.count) % themes.count
        return WeeklyChallenge(weekKey: key, theme: themes[slot])
    }

    public static func weekKey(for date: Date) -> String {
        weekKey(for: date, calendar: isoCalendar)
    }

    public static func weekKey(for date: Date, calendar: Calendar) -> String {
        let year = calendar.component(.yearForWeekOfYear, from: date)
        let week = calendar.component(.weekOfYear, from: date)
        return String(format: "%04d-W%02d", year, week)
    }

    /// A stable, increasing week number. `year * 53 + week` keeps consecutive
    /// weeks adjacent across year boundaries (a year has at most 53 ISO weeks).
    public static func weekIndex(for date: Date) -> Int {
        weekIndex(for: date, calendar: isoCalendar)
    }

    public static func weekIndex(for date: Date, calendar: Calendar) -> Int {
        let year = calendar.component(.yearForWeekOfYear, from: date)
        let week = calendar.component(.weekOfYear, from: date)
        return year * 53 + week
    }

    public static func weekStart(for date: Date) -> Date? {
        weekStart(for: date, calendar: isoCalendar)
    }

    public static func weekStart(for date: Date, calendar: Calendar) -> Date? {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: parts)
    }

    public static func theme(id: String) -> WeeklyTheme? {
        themes.first { $0.id == id }
    }

    public static func bookmarkID(weekKey: String, theme: WeeklyTheme) -> String {
        "b-\(weekKey)-\(theme.id)"
    }

    public static func bookmark(for id: String) -> CollectedBookmark? {
        bookmark(for: id, calendar: isoCalendar)
    }

    public static func bookmark(for id: String, calendar: Calendar) -> CollectedBookmark? {
        guard id.hasPrefix("b-") else { return nil }
        let parts = id.dropFirst(2).split(separator: "-", maxSplits: 2)
        guard parts.count == 3,
              parts[0].count == 4,
              parts[1].hasPrefix("W"),
              let theme = theme(id: String(parts[2]))
        else { return nil }
        let weekKey = "\(parts[0])-\(parts[1])"
        return CollectedBookmark(
            weekKey: weekKey,
            theme: theme,
            weekStart: weekStart(forWeekKey: weekKey, calendar: calendar)
        )
    }

    public static func weekStart(forWeekKey key: String) -> Date? {
        weekStart(forWeekKey: key, calendar: isoCalendar)
    }

    public static func weekStart(forWeekKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 2,
              parts[1].hasPrefix("W"),
              let year = Int(parts[0]),
              let week = Int(parts[1].dropFirst())
        else { return nil }
        var components = DateComponents()
        components.yearForWeekOfYear = year
        components.weekOfYear = week
        return calendar.date(from: components)
    }

    // MARK: - Content

    private static func theme(
        id: String,
        title: String,
        subtitle: String,
        words: [CuratedWord],
        sentences: [CuratedSentence]
    ) -> WeeklyTheme {
        WeeklyTheme(
            id: id,
            title: title,
            subtitle: subtitle,
            steps: [
                board(id, 0, "\(title) 기억", "단어 여섯 쌍을 뒤집어 맞춰요", .memory, words: words),
                board(id, 1, "\(title) 단어", "단어와 뜻을 짝지어요", .wordMatch, words: Array(words.prefix(5))),
                board(id, 2, "\(title) 문장", "문장 조각을 원래대로 놓아요", .scramble, sentences: sentences)
            ]
        )
    }

    private static func board(
        _ theme: String,
        _ index: Int,
        _ title: String,
        _ subtitle: String,
        _ kind: CuratedKind,
        words: [CuratedWord] = [],
        sentences: [CuratedSentence] = []
    ) -> CuratedBoard {
        CuratedBoard(
            id: "weekly-\(theme)-\(index + 1)",
            chapter: 0,
            index: index,
            title: title,
            subtitle: subtitle,
            kind: kind,
            words: words,
            sentences: sentences
        )
    }

    private static let travelTheme = theme(
        id: "tabi",
        title: "旅",
        subtitle: "길 위에서 만나는 말",
        words: [
            CuratedWord("旅", "たび", "여행"),
            CuratedWord("駅", "えき", "역"),
            CuratedWord("電車", "でんしゃ", "전철"),
            CuratedWord("切符", "きっぷ", "표"),
            CuratedWord("宿", "やど", "숙소"),
            CuratedWord("地図", "ちず", "지도")
        ],
        sentences: [
            CuratedSentence(["駅まで", "ゆっくり", "歩いた。"], reading: "えきまでゆっくりあるいた。", meaning: "역까지 천천히 걸었다."),
            CuratedSentence(["切符を", "一枚", "買った。"], reading: "きっぷをいちまいかった。", meaning: "표를 한 장 샀다."),
            CuratedSentence(["宿は", "静かで", "よかった。"], reading: "やどはしずかでよかった。", meaning: "숙소는 조용해서 좋았다."),
            CuratedSentence(["地図を", "見ながら", "行こう。"], reading: "ちずをみながらいこう。", meaning: "지도를 보면서 가자.")
        ]
    )

    private static let foodTheme = theme(
        id: "shoku",
        title: "食",
        subtitle: "식탁 위의 말",
        words: [
            CuratedWord("水", "みず", "물"),
            CuratedWord("お茶", "おちゃ", "차"),
            CuratedWord("米", "こめ", "쌀"),
            CuratedWord("魚", "さかな", "생선"),
            CuratedWord("味", "あじ", "맛"),
            CuratedWord("台所", "だいどころ", "부엌")
        ],
        sentences: [
            CuratedSentence(["お茶を", "一杯", "ください。"], reading: "おちゃをいっぱいください。", meaning: "차 한 잔 주세요."),
            CuratedSentence(["魚が", "とても", "おいしい。"], reading: "さかながとてもおいしい。", meaning: "생선이 아주 맛있다."),
            CuratedSentence(["朝ごはんを", "ゆっくり", "食べた。"], reading: "あさごはんをゆっくりたべた。", meaning: "아침을 천천히 먹었다."),
            CuratedSentence(["味は", "少し", "薄い。"], reading: "あじはすこしうすい。", meaning: "맛이 조금 싱겁다.")
        ]
    )

    private static let natureTheme = theme(
        id: "shizen",
        title: "自然",
        subtitle: "바람과 빛의 말",
        words: [
            CuratedWord("海", "うみ", "바다"),
            CuratedWord("山", "やま", "산"),
            CuratedWord("空", "そら", "하늘"),
            CuratedWord("風", "かぜ", "바람"),
            CuratedWord("光", "ひかり", "빛"),
            CuratedWord("雨", "あめ", "비")
        ],
        sentences: [
            CuratedSentence(["海へ", "いつか", "行きたい。"], reading: "うみへいつかいきたい。", meaning: "언젠가 바다에 가고 싶다."),
            CuratedSentence(["山の上は", "とても", "寒い。"], reading: "やまのうえはとてもさむい。", meaning: "산 위는 아주 춥다."),
            CuratedSentence(["風が", "とても", "気持ちいい。"], reading: "かぜがとてもきもちいい。", meaning: "바람이 아주 기분 좋다."),
            CuratedSentence(["雨が", "今にも", "降りそうだ。"], reading: "あめがいまにもふりそうだ。", meaning: "비가 곧 내릴 것 같다.")
        ]
    )

    private static let wordTheme = theme(
        id: "kotoba",
        title: "言葉",
        subtitle: "주고받는 말",
        words: [
            CuratedWord("言葉", "ことば", "말"),
            CuratedWord("声", "こえ", "목소리"),
            CuratedWord("本", "ほん", "책"),
            CuratedWord("手紙", "てがみ", "편지"),
            CuratedWord("名前", "なまえ", "이름"),
            CuratedWord("心", "こころ", "마음")
        ],
        sentences: [
            CuratedSentence(["言葉を", "少しずつ", "覚える。"], reading: "ことばをすこしずつおぼえる。", meaning: "말을 조금씩 외운다."),
            CuratedSentence(["遠くから", "声が", "聞こえる。"], reading: "とおくからこえがきこえる。", meaning: "멀리서 목소리가 들린다."),
            CuratedSentence(["本を", "読む", "時間が", "好きだ。"], reading: "ほんをよむじかんがすきだ。", meaning: "책 읽는 시간이 좋다."),
            CuratedSentence(["友達に", "手紙を", "書いた。"], reading: "ともだちにてがみをかいた。", meaning: "친구에게 편지를 썼다.")
        ]
    )

    private static let nightTheme = theme(
        id: "yoru",
        title: "夜",
        subtitle: "밤에 남는 말",
        words: [
            CuratedWord("夜", "よる", "밤"),
            CuratedWord("星", "ほし", "별"),
            CuratedWord("月", "つき", "달"),
            CuratedWord("夢", "ゆめ", "꿈"),
            CuratedWord("窓", "まど", "창"),
            CuratedWord("灯り", "あかり", "불빛")
        ],
        sentences: [
            CuratedSentence(["夜の", "町は", "きれいだ。"], reading: "よるのまちはきれいだ。", meaning: "밤의 거리는 아름답다."),
            CuratedSentence(["今夜は", "星が", "見える。"], reading: "こんやはほしがみえる。", meaning: "오늘 밤은 별이 보인다."),
            CuratedSentence(["月が", "白く", "光る。"], reading: "つきがしろくひかる。", meaning: "달이 하얗게 빛난다."),
            CuratedSentence(["窓から", "光が", "差す。"], reading: "まどからひかりがさす。", meaning: "창문에서 빛이 든다.")
        ]
    )

    private static let memoryTheme = theme(
        id: "omoide",
        title: "思い出",
        subtitle: "남겨 두는 말",
        words: [
            CuratedWord("写真", "しゃしん", "사진"),
            CuratedWord("時間", "じかん", "시간"),
            CuratedWord("町", "まち", "거리"),
            CuratedWord("友達", "ともだち", "친구"),
            CuratedWord("夢", "ゆめ", "꿈"),
            CuratedWord("旅", "たび", "여행")
        ],
        sentences: [
            CuratedSentence(["みんなで", "写真を", "撮ろう。"], reading: "みんなでしゃしんをとろう。", meaning: "다 같이 사진을 찍자."),
            CuratedSentence(["友達に", "また", "会えた。"], reading: "ともだちにまたあえた。", meaning: "친구를 다시 만났다."),
            CuratedSentence(["長い", "夢を", "見た。"], reading: "ながいゆめをみた。", meaning: "긴 꿈을 꿨다."),
            CuratedSentence(["旅の", "朝は", "早い。"], reading: "たびのあさははやい。", meaning: "여행의 아침은 이르다.")
        ]
    )
}
