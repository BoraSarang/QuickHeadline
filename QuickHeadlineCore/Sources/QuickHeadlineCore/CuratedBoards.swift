import Foundation

// MARK: - Curated material

/// A word written for a curated board. Unlike the free-play games, these do not
/// come from the reader's own stories — a 短編集 board is a small printed card
/// you can pick up before you have read anything.
public struct CuratedWord: Hashable, Sendable {
    public var word: String
    public var reading: String
    public var meaning: String

    public init(_ word: String, _ reading: String, _ meaning: String) {
        self.word = word
        self.reading = reading
        self.meaning = meaning
    }
}

/// One sentence for a curated board. `tokens` are the pieces the player puts
/// back in order, so they must join to the original sentence exactly.
public struct CuratedSentence: Hashable, Sendable {
    public var tokens: [String]
    public var reading: String
    public var meaning: String

    public init(_ tokens: [String], reading: String, meaning: String) {
        self.tokens = tokens
        self.reading = reading
        self.meaning = meaning
    }

    public var text: String { tokens.joined() }
}

// MARK: - Board

public enum CuratedKind: String, Codable, Sendable {
    case kanaMatch
    /// Hiragana on one card, the same sound in katakana on the other. A plain
    /// kana match would show two cards reading "아", which is ambiguous, so this
    /// kind pairs the two scripts instead.
    case scriptMatch
    case kanaListen
    case kanaPath
    case wordMatch
    case scramble
    /// Six word pairs turned face down. Used by the weekly collection.
    case memory

    public var mode: GameMode {
        switch self {
        case .kanaMatch, .scriptMatch: return .kanaMatch
        case .kanaListen: return .kanaListen
        case .kanaPath: return .kanaPath
        case .wordMatch: return .wordMatch
        case .scramble: return .sentenceScramble
        case .memory: return .memory
        }
    }
}

public struct CuratedBoard: Identifiable, Hashable, Sendable {
    public var id: String
    public var chapter: Int
    /// Zero-based position inside the chapter. Board 0 is open as soon as the
    /// chapter is; every later board waits for the one before it.
    public var index: Int
    public var title: String
    public var subtitle: String
    public var kind: CuratedKind
    public var kana: [String]
    public var words: [CuratedWord]
    public var sentences: [CuratedSentence]

    public init(
        id: String,
        chapter: Int,
        index: Int,
        title: String,
        subtitle: String,
        kind: CuratedKind,
        kana: [String] = [],
        words: [CuratedWord] = [],
        sentences: [CuratedSentence] = []
    ) {
        self.id = id
        self.chapter = chapter
        self.index = index
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.kana = kana
        self.words = words
        self.sentences = sentences
    }

    public var mode: GameMode { kind.mode }

    public var kanaPairs: [KanaPair] {
        kana.map { character in
            KanaPair(
                character: character,
                reading: MiniDictionary.kanaLabel(character),
                script: KanaScript.of(character) ?? .hiragana
            )
        }
    }

    /// Hiragana/katakana pairs for a script-match board. Only kana that have a
    /// katakana counterpart survive, so a stray kanji never breaks a board.
    public var scriptPairs: [(hiragana: String, katakana: String)] {
        kana.compactMap { character in
            guard let katakana = Self.katakana(for: character) else { return nil }
            return (character, katakana)
        }
    }

    static func katakana(for character: String) -> String? {
        guard character.count == 1,
              let scalar = character.unicodeScalars.first,
              (0x3041...0x3096).contains(scalar.value),
              let converted = UnicodeScalar(scalar.value + 0x60)
        else { return nil }
        return String(Character(converted))
    }

    public var wordPairs: [WordPair] {
        words.map { entry in
            WordPair(
                word: entry.word,
                reading: entry.reading,
                meaning: entry.meaning,
                language: .japanese,
                tappedAt: Date(timeIntervalSince1970: 0)
            )
        }
    }

    /// Six theme words as memory pairs. The weekly memory board passes its own
    /// words here, so the board does not need a second content type.
    public var memoryPairs: [MemoryPair] {
        words.map { MemoryPair(term: $0.word, answer: $0.meaning, hint: $0.reading) }
    }

    public var sentencePuzzles: [SentencePuzzle] {
        sentences.enumerated().map { offset, entry in
            SentencePuzzle(
                sentenceID: Self.stableID(id + "-s\(offset)"),
                articleID: Self.stableID(id),
                articleTitle: title,
                text: entry.text,
                reading: entry.reading,
                meaning: entry.meaning,
                tokens: entry.tokens,
                language: .japanese
            )
        }
    }

    /// A UUID that stays the same between launches, so a board's sentences keep
    /// their identity even though they are not stored in `data.json`.
    private static func stableID(_ seed: String) -> UUID {
        var bytes = Array(seed.utf8.prefix(16))
        while bytes.count < 16 { bytes.append(0x2D) }
        let hex = bytes.map { String(format: "%02X", $0) }.joined()
        let formatted = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-4\(hex.dropFirst(13).prefix(3))-8\(hex.dropFirst(17).prefix(3))-\(hex.dropFirst(20).prefix(12))"
        return UUID(uuidString: formatted) ?? UUID()
    }
}

// MARK: - Chapter

public struct CuratedChapter: Identifiable, Hashable, Sendable {
    public var number: Int
    public var title: String
    public var subtitle: String
    /// Stars needed before the chapter opens. Chapter one is always open.
    public var starRequirement: Int

    public var id: Int { number }

    public init(number: Int, title: String, subtitle: String, starRequirement: Int) {
        self.number = number
        self.title = title
        self.subtitle = subtitle
        self.starRequirement = starRequirement
    }
}

// MARK: - Catalog

public enum CuratedCatalog {
    public static let chapters: [CuratedChapter] = [
        CuratedChapter(number: 1, title: "あいうえお", subtitle: "히라가나 첫 글자", starRequirement: 0),
        CuratedChapter(number: 2, title: "アイウエオ", subtitle: "가타카나 첫 글자", starRequirement: 5),
        CuratedChapter(number: 3, title: "ことば", subtitle: "단어와 뜻", starRequirement: 10),
        CuratedChapter(number: 4, title: "ぶん", subtitle: "문장 조각", starRequirement: 15),
        CuratedChapter(number: 5, title: "まぜこぜ", subtitle: "섞어서 한 번 더", starRequirement: 20)
    ]

    public static let boards: [CuratedBoard] = hiraganaBoards
        + katakanaBoards
        + wordBoards
        + sentenceBoards
        + mixedBoards

    public static var boardCount: Int { boards.count }

    public static func chapter(_ number: Int) -> CuratedChapter? {
        chapters.first { $0.number == number }
    }

    public static func boards(inChapter number: Int) -> [CuratedBoard] {
        boards.filter { $0.chapter == number }.sorted { $0.index < $1.index }
    }

    public static func board(_ id: String) -> CuratedBoard? {
        boards.first { $0.id == id }
    }

    public static func isChapterOpen(_ chapter: CuratedChapter, stars: Int) -> Bool {
        stars >= chapter.starRequirement
    }

    public static func isChapterOpen(_ number: Int, stars: Int) -> Bool {
        guard let chapter = chapter(number) else { return false }
        return isChapterOpen(chapter, stars: stars)
    }

    /// A board opens when its chapter is open and the board before it is done.
    public static func isBoardOpen(
        _ board: CuratedBoard,
        cleared: Set<String>,
        stars: Int
    ) -> Bool {
        guard isChapterOpen(board.chapter, stars: stars) else { return false }
        guard board.index > 0 else { return true }
        let siblings = boards(inChapter: board.chapter)
        guard let previous = siblings.first(where: { $0.index == board.index - 1 }) else {
            return true
        }
        return cleared.contains(previous.id)
    }

    public static func clearedCount(inChapter number: Int, cleared: Set<String>) -> Int {
        boards(inChapter: number).filter { cleared.contains($0.id) }.count
    }

    public static func isChapterComplete(_ number: Int, cleared: Set<String>) -> Bool {
        let siblings = boards(inChapter: number)
        return !siblings.isEmpty && siblings.allSatisfy { cleared.contains($0.id) }
    }

    /// The next board worth playing: the first open, uncleared board in catalog
    /// order. `nil` when the whole collection is finished.
    public static func nextBoard(cleared: Set<String>, stars: Int) -> CuratedBoard? {
        boards.first { !cleared.contains($0.id) && isBoardOpen($0, cleared: cleared, stars: stars) }
    }

    public static func clearedTotal(_ cleared: Set<String>) -> Int {
        boards.filter { cleared.contains($0.id) }.count
    }

    // MARK: - Content

    private static func kanaBoard(
        _ chapter: Int,
        _ index: Int,
        _ title: String,
        _ subtitle: String,
        _ kind: CuratedKind,
        _ kana: [String]
    ) -> CuratedBoard {
        CuratedBoard(
            id: "c\(chapter)-\(index + 1)",
            chapter: chapter,
            index: index,
            title: title,
            subtitle: subtitle,
            kind: kind,
            kana: kana
        )
    }

    private static let hiraganaBoards: [CuratedBoard] = [
        kanaBoard(1, 0, "あいうえお", "다섯 글자를 짝지어요", .kanaMatch, ["あ", "い", "う", "え", "お"]),
        kanaBoard(1, 1, "あと か", "여덟 글자를 듣고 골라요", .kanaListen, ["あ", "い", "う", "え", "お", "か", "き", "く"]),
        kanaBoard(1, 2, "あ〜こ", "같은 소리로 길을 이어요", .kanaPath, ["あ", "い", "う", "え", "お", "か", "き", "く", "け", "こ"]),
        kanaBoard(1, 3, "さしすせそ", "다섯 글자를 짝지어요", .kanaMatch, ["さ", "し", "す", "せ", "そ"]),
        kanaBoard(1, 4, "たと な", "열 글자를 듣고 골라요", .kanaListen, ["た", "ち", "つ", "て", "と", "な", "に", "ぬ", "ね", "の"]),
        kanaBoard(1, 5, "あ〜と", "스무 글자로 긴 길을 놓아요", .kanaPath, ["あ", "い", "う", "え", "お", "か", "き", "く", "け", "こ", "さ", "し", "す", "せ", "そ", "た", "ち", "つ", "て", "と"])
    ]

    private static let katakanaBoards: [CuratedBoard] = [
        kanaBoard(2, 0, "アイウエオ", "다섯 글자를 짝지어요", .kanaMatch, ["ア", "イ", "ウ", "エ", "オ"]),
        kanaBoard(2, 1, "アと カ", "여덟 글자를 듣고 골라요", .kanaListen, ["ア", "イ", "ウ", "エ", "オ", "カ", "キ", "ク"]),
        kanaBoard(2, 2, "ア〜コ", "같은 소리로 길을 이어요", .kanaPath, ["ア", "イ", "ウ", "エ", "オ", "カ", "キ", "ク", "ケ", "コ"]),
        kanaBoard(2, 3, "サシスセソ", "다섯 글자를 짝지어요", .kanaMatch, ["サ", "シ", "ス", "セ", "ソ"]),
        kanaBoard(2, 4, "タと ナ", "열 글자를 듣고 골라요", .kanaListen, ["タ", "チ", "ツ", "テ", "ト", "ナ", "ニ", "ヌ", "ネ", "ノ"]),
        kanaBoard(2, 5, "ア〜ト", "스무 글자로 긴 길을 놓아요", .kanaPath, ["ア", "イ", "ウ", "エ", "オ", "カ", "キ", "ク", "ケ", "コ", "サ", "シ", "ス", "セ", "ソ", "タ", "チ", "ツ", "テ", "ト"])
    ]

    private static let wordBoards: [CuratedBoard] = [
        wordBoard(0, "旅の言葉", "여행에서 만나는 다섯 단어", [
            CuratedWord("旅", "たび", "여행"),
            CuratedWord("駅", "えき", "역"),
            CuratedWord("電車", "でんしゃ", "전철"),
            CuratedWord("切符", "きっぷ", "표"),
            CuratedWord("宿", "やど", "숙소")
        ]),
        wordBoard(1, "海と山", "풍경을 이루는 다섯 단어", [
            CuratedWord("海", "うみ", "바다"),
            CuratedWord("山", "やま", "산"),
            CuratedWord("空", "そら", "하늘"),
            CuratedWord("風", "かぜ", "바람"),
            CuratedWord("光", "ひかり", "빛")
        ]),
        wordBoard(2, "食べもの", "식탁 위의 다섯 단어", [
            CuratedWord("水", "みず", "물"),
            CuratedWord("お茶", "おちゃ", "차"),
            CuratedWord("米", "こめ", "쌀"),
            CuratedWord("魚", "さかな", "생선"),
            CuratedWord("味", "あじ", "맛")
        ]),
        wordBoard(3, "毎日", "하루를 감싸는 다섯 단어", [
            CuratedWord("朝", "あさ", "아침"),
            CuratedWord("夜", "よる", "밤"),
            CuratedWord("雨", "あめ", "비"),
            CuratedWord("雪", "ゆき", "눈"),
            CuratedWord("道", "みち", "길")
        ]),
        wordBoard(4, "人と心", "마음 가까이의 다섯 단어", [
            CuratedWord("友達", "ともだち", "친구"),
            CuratedWord("言葉", "ことば", "말"),
            CuratedWord("心", "こころ", "마음"),
            CuratedWord("声", "こえ", "목소리"),
            CuratedWord("夢", "ゆめ", "꿈")
        ]),
        wordBoard(5, "思い出", "남겨 두는 다섯 단어", [
            CuratedWord("写真", "しゃしん", "사진"),
            CuratedWord("手紙", "てがみ", "편지"),
            CuratedWord("本", "ほん", "책"),
            CuratedWord("時間", "じかん", "시간"),
            CuratedWord("町", "まち", "거리")
        ])
    ]

    private static func wordBoard(
        _ index: Int,
        _ title: String,
        _ subtitle: String,
        _ words: [CuratedWord]
    ) -> CuratedBoard {
        CuratedBoard(
            id: "c3-\(index + 1)",
            chapter: 3,
            index: index,
            title: title,
            subtitle: subtitle,
            kind: .wordMatch,
            words: words
        )
    }

    private static let sentenceBoards: [CuratedBoard] = [
        sentenceBoard(0, "あさ", "아침의 네 문장", [
            CuratedSentence(["今日は", "雨が", "降る。"], reading: "きょうはあめがふる。", meaning: "오늘은 비가 온다."),
            CuratedSentence(["朝の", "電車は", "静かだ。"], reading: "あさのでんしゃはしずかだ。", meaning: "아침 전철은 조용하다."),
            CuratedSentence(["お茶を", "一杯", "ください。"], reading: "おちゃをいっぱいください。", meaning: "차 한 잔 주세요."),
            CuratedSentence(["駅まで", "ゆっくり", "歩いた。"], reading: "えきまでゆっくりあるいた。", meaning: "역까지 천천히 걸었다.")
        ]),
        sentenceBoard(1, "うみ", "바다의 네 문장", [
            CuratedSentence(["海へ", "いつか", "行きたい。"], reading: "うみへいつかいきたい。", meaning: "언젠가 바다에 가고 싶다."),
            CuratedSentence(["今日の", "空が", "青い。"], reading: "きょうのそらがあおい。", meaning: "오늘 하늘이 푸르다."),
            CuratedSentence(["風が", "とても", "気持ちいい。"], reading: "かぜがとてもきもちいい。", meaning: "바람이 아주 기분 좋다."),
            CuratedSentence(["この", "魚が", "おいしい。"], reading: "このさかながおいしい。", meaning: "이 생선이 맛있다.")
        ]),
        sentenceBoard(2, "やま", "산의 네 문장", [
            CuratedSentence(["山の", "上は", "寒い。"], reading: "やまのうえはさむい。", meaning: "산 위는 춥다."),
            CuratedSentence(["雪が", "白く", "光る。"], reading: "ゆきがしろくひかる。", meaning: "눈이 하얗게 빛난다."),
            CuratedSentence(["山の", "道が", "長い。"], reading: "やまのみちがながい。", meaning: "산길이 길다."),
            CuratedSentence(["宿に", "やっと", "着いた。"], reading: "やどにやっとついた。", meaning: "숙소에 겨우 도착했다.")
        ]),
        sentenceBoard(3, "よる", "밤의 네 문장", [
            CuratedSentence(["夜の", "町は", "きれいだ。"], reading: "よるのまちはきれいだ。", meaning: "밤의 거리는 아름답다."),
            CuratedSentence(["庭に", "花が", "咲いた。"], reading: "にわにはながさいた。", meaning: "마당에 꽃이 피었다."),
            CuratedSentence(["今夜は", "星が", "見える。"], reading: "こんやはほしがみえる。", meaning: "오늘 밤은 별이 보인다."),
            CuratedSentence(["長い", "夢を", "見た。"], reading: "ながいゆめをみた。", meaning: "긴 꿈을 꿨다.")
        ]),
        sentenceBoard(4, "てがみ", "편지의 네 문장", [
            CuratedSentence(["友達に", "手紙を", "書く。"], reading: "ともだちにてがみをかく。", meaning: "친구에게 편지를 쓴다."),
            CuratedSentence(["みんなで", "写真を", "撮ろう。"], reading: "みんなでしゃしんをとろう。", meaning: "다 같이 사진을 찍자."),
            CuratedSentence(["本を", "読む", "時間が", "好きだ。"], reading: "ほんをよむじかんがすきだ。", meaning: "책 읽는 시간이 좋다."),
            CuratedSentence(["言葉を", "少しずつ", "覚える。"], reading: "ことばをすこしずつおぼえる。", meaning: "말을 조금씩 외운다.")
        ]),
        sentenceBoard(5, "こころ", "마음의 네 문장", [
            CuratedSentence(["ふいに", "心が", "温かい。"], reading: "ふいにこころがあたたかい。", meaning: "문득 마음이 따뜻하다."),
            CuratedSentence(["遠くから", "声が", "聞こえる。"], reading: "とおくからこえがきこえる。", meaning: "멀리서 목소리가 들린다."),
            CuratedSentence(["窓から", "光が", "差す。"], reading: "まどからひかりがさす。", meaning: "창문에서 빛이 든다."),
            CuratedSentence(["旅の", "朝は", "早い。"], reading: "たびのあさははやい。", meaning: "여행의 아침은 이르다.")
        ])
    ]

    private static func sentenceBoard(
        _ index: Int,
        _ title: String,
        _ subtitle: String,
        _ sentences: [CuratedSentence]
    ) -> CuratedBoard {
        CuratedBoard(
            id: "c4-\(index + 1)",
            chapter: 4,
            index: index,
            title: title,
            subtitle: subtitle,
            kind: .scramble,
            sentences: sentences
        )
    }

    private static let mixedKana = ["あ", "ア", "か", "カ", "さ", "サ", "た", "タ", "な", "ナ"]

    private static let mixedBoards: [CuratedBoard] = [
        kanaBoard(5, 0, "まぜこぜ", "히라가나와 가타카나를 짝지어요", .scriptMatch, ["あ", "か", "さ", "た", "な"]),
        CuratedBoard(
            id: "c5-2",
            chapter: 5,
            index: 1,
            title: "ことば もう一度",
            subtitle: "앞에서 만난 단어를 다시",
            kind: .wordMatch,
            words: [
                CuratedWord("旅", "たび", "여행"),
                CuratedWord("海", "うみ", "바다"),
                CuratedWord("友達", "ともだち", "친구"),
                CuratedWord("写真", "しゃしん", "사진"),
                CuratedWord("心", "こころ", "마음")
            ]
        ),
        CuratedBoard(
            id: "c5-3",
            chapter: 5,
            index: 2,
            title: "ぶん もう一度",
            subtitle: "짧은 문장을 다시 놓아요",
            kind: .scramble,
            sentences: [
                CuratedSentence(["今日も", "いい", "天気だ。"], reading: "きょうもいいてんきだ。", meaning: "오늘도 좋은 날씨다."),
                CuratedSentence(["君に", "また", "会いたい。"], reading: "きみにまたあいたい。", meaning: "너를 다시 만나고 싶다."),
                CuratedSentence(["電車が", "もう", "来た。"], reading: "でんしゃがもうきた。", meaning: "전철이 벌써 왔다."),
                CuratedSentence(["この", "本は", "面白い。"], reading: "このほんはおもしろい。", meaning: "이 책은 재미있다.")
            ]
        ),
        kanaBoard(5, 3, "みみ もう一度", "섞인 열 글자를 듣고 골라요", .kanaListen, mixedKana),
        kanaBoard(5, 4, "ながい みち", "섞인 스무 글자로 길을 놓아요", .kanaPath, ["あ", "ア", "か", "カ", "さ", "サ", "た", "タ", "な", "ナ", "は", "ハ", "ま", "マ", "や", "ヤ", "ら", "ラ", "わ", "ワ"]),
        kanaBoard(5, 5, "さいごの は", "마지막 다섯 쌍", .kanaMatch, ["は", "ハ", "ひ", "ヒ", "ふ", "フ", "へ", "ヘ", "ほ", "ホ"])
    ]
}
