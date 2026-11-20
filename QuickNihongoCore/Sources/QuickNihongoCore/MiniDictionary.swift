import Foundation

/// Small offline glossary that keeps the third line useful before (or without)
/// the on-device translation model. Live text falls back to Translation.
public enum MiniDictionary {
    public struct Entry: Sendable, Hashable {
        public var surface: String
        public var reading: String
        public var meaning: String

        public init(surface: String, reading: String, meaning: String) {
            self.surface = surface
            self.reading = reading
            self.meaning = meaning
        }
    }

    private static let words: [String: Entry] = {
        let rows: [(String, String, String)] = [
            ("京都", "きょうと", "교토"),
            ("東京", "とうきょう", "도쿄"),
            ("大阪", "おおさか", "오사카"),
            ("朝", "あさ", "아침"),
            ("朝ごはん", "あさごはん", "아침밥"),
            ("夜", "よる", "밤"),
            ("今日", "きょう", "오늘"),
            ("明日", "あした", "내일"),
            ("昨日", "きのう", "어제"),
            ("喫茶店", "きっさてん", "찻집"),
            ("コーヒー", "こーひー", "커피"),
            ("お茶", "おちゃ", "차"),
            ("パン", "ぱん", "빵"),
            ("トースト", "とーすと", "토스트"),
            ("たまご", "たまご", "달걀"),
            ("静か", "しずか", "조용함"),
            ("少し", "すこし", "조금"),
            ("光", "ひかり", "빛"),
            ("窓", "まど", "창문"),
            ("本", "ほん", "책"),
            ("ノート", "のーと", "노트"),
            ("ページ", "ぺーじ", "페이지"),
            ("日付", "ひづけ", "날짜"),
            ("旅", "たび", "여행"),
            ("旅行", "りょこう", "여행"),
            ("支度", "したく", "준비"),
            ("荷物", "にもつ", "짐"),
            ("電車", "でんしゃ", "전철"),
            ("駅", "えき", "역"),
            ("会社", "かいしゃ", "회사"),
            ("学生", "がくせい", "학생"),
            ("街", "まち", "거리"),
            ("家", "いえ", "집"),
            ("時間", "じかん", "시간"),
            ("発見", "はっけん", "발견"),
            ("準備", "じゅんび", "준비"),
            ("満足", "まんぞく", "만족"),
            ("一行", "いちぎょう", "한 줄"),
            ("観光地", "かんこうち", "관광지"),
            ("自分", "じぶん", "자신"),
            ("心", "こころ", "마음"),
            ("声", "こえ", "목소리"),
            ("空", "そら", "하늘"),
            ("雨", "あめ", "비"),
            ("犬", "いぬ", "개"),
            ("猫", "ねこ", "고양이"),
            ("友達", "ともだち", "친구"),
            ("仕事", "しごと", "일"),
            ("写真", "しゃしん", "사진"),
            ("音楽", "おんがく", "음악"),
            ("読む", "よむ", "읽다"),
            ("書く", "かく", "쓰다"),
            ("歩く", "あるく", "걷다"),
            ("食べる", "たべる", "먹다"),
            ("飲む", "のむ", "마시다"),
            ("見る", "みる", "보다"),
            ("聞く", "きく", "듣다")
        ]
        var map: [String: Entry] = [:]
        for row in rows {
            map[row.0] = Entry(surface: row.0, reading: row.1, meaning: row.2)
        }
        return map
    }()

    private static let kanji: [String: (String, String)] = [
        "京": ("きょう", "수도"),
        "都": ("と", "도시"),
        "東": ("とう", "동쪽"),
        "大": ("おお", "큰"),
        "阪": ("さか", "언덕"),
        "朝": ("あさ", "아침"),
        "夜": ("よる", "밤"),
        "今": ("いま", "지금"),
        "日": ("ひ", "날"),
        "明": ("あか", "밝음"),
        "昨": ("さく", "어제"),
        "喫": ("きつ", "마실"),
        "茶": ("ちゃ", "차"),
        "店": ("みせ", "가게"),
        "静": ("しず", "조용함"),
        "少": ("すこ", "적음"),
        "光": ("ひかり", "빛"),
        "窓": ("まど", "창문"),
        "本": ("ほん", "책"),
        "旅": ("たび", "여행"),
        "行": ("い", "가다"),
        "支": ("し", "받치다"),
        "度": ("ど", "정도"),
        "荷": ("に", "짐"),
        "物": ("もの", "물건"),
        "電": ("でん", "전기"),
        "車": ("しゃ", "수레"),
        "駅": ("えき", "역"),
        "会": ("かい", "모임"),
        "社": ("しゃ", "회사"),
        "学": ("がく", "배움"),
        "生": ("せい", "삶"),
        "街": ("まち", "거리"),
        "家": ("いえ", "집"),
        "時": ("とき", "때"),
        "間": ("あいだ", "사이"),
        "発": ("はつ", "피어남"),
        "見": ("み", "보다"),
        "準": ("じゅん", "기준"),
        "備": ("び", "갖춤"),
        "満": ("まん", "가득"),
        "足": ("そく", "발"),
        "一": ("いち", "하나"),
        "観": ("かん", "보다"),
        "地": ("ち", "땅"),
        "心": ("こころ", "마음"),
        "声": ("こえ", "목소리"),
        "空": ("そら", "하늘"),
        "雨": ("あめ", "비"),
        "犬": ("いぬ", "개"),
        "猫": ("ねこ", "고양이"),
        "友": ("とも", "친구"),
        "仕": ("し", "섬기다"),
        "事": ("こと", "일"),
        "写": ("しゃ", "베끼다"),
        "真": ("しん", "참"),
        "音": ("おと", "소리"),
        "楽": ("がく", "즐거움"),
        "読": ("よ", "읽다"),
        "書": ("か", "쓰다"),
        "歩": ("ある", "걷다"),
        "食": ("た", "먹다"),
        "飲": ("の", "마시다"),
        "聞": ("き", "듣다"),
        "私": ("わたし", "나"),
        "人": ("ひと", "사람"),
        "言": ("こと", "말"),
        "思": ("おも", "생각"),
        "新": ("あたら", "새"),
        "青": ("あお", "파랑"),
        "開": ("あ", "열다"),
        "待": ("ま", "기다리다"),
        "帰": ("かえ", "돌아가다"),
        "考": ("かんが", "생각"),
        "着": ("つ", "도착"),
        "知": ("し", "알다"),
        "笑": ("わら", "웃음"),
        "紙": ("かみ", "종이"),
        "細": ("ほそ", "가늘"),
        "落": ("お", "떨어짐"),
        "表": ("ひょう", "표"),
        "買": ("か", "사다"),
        "近": ("ちか", "가까움"),
        "遠": ("とお", "멀음"),
        "過": ("す", "지나감"),
        "道": ("みち", "길"),
        "重": ("おも", "무거움"),
        "軽": ("かる", "가벼움"),
        "進": ("すす", "나아감"),
        "決": ("き", "정함"),
        "続": ("つづ", "계속"),
        "始": ("はじ", "시작"),
        "終": ("お", "끝"),
        "分": ("わ", "나눔"),
        "不": ("ふ", "아님"),
        "安": ("やす", "편안"),
        "高": ("たか", "높음"),
        "長": ("なが", "긺"),
        "短": ("みじか", "짧음"),
        "白": ("しろ", "하양"),
        "赤": ("あか", "빨강"),
        "花": ("はな", "꽃"),
        "山": ("やま", "산"),
        "川": ("かわ", "강"),
        "海": ("うみ", "바다")
    ]

    public static func lookup(_ surface: String) -> Entry? {
        let key = surface.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "、。！？「」『』（）")))
        if let hit = words[key] { return hit }
        if let hit = words[surface] { return hit }
        return nil
    }

    public static func character(_ character: String) -> (reading: String, meaning: String)? {
        guard character.count == 1, let hit = kanji[character] else { return nil }
        return (hit.0, hit.1)
    }

    /// Korean syllable label for the 46 basic kana (used by the character book).
    public static func kanaLabel(_ kana: String) -> String {
        if kana == "ん" { return "응" }
        if kana == "を" { return "오" }
        let transcribed = KanaHangul.transcribe(kana)
        return transcribed.isEmpty ? kana : transcribed
    }

    public static func characterReading(_ character: String) -> String {
        if character.count == 1, let hit = kanji[character] { return hit.0 }
        if character.count == 1 {
            let transcribed = KanaHangul.transcribe(character)
            return transcribed.isEmpty ? character : transcribed
        }
        return character
    }

    public static func characterMeaning(_ character: String) -> String {
        if character.count == 1, let hit = kanji[character] { return hit.1 }
        if character.count == 1, KanaHangul.transcribe(character) != character {
            return "가나"
        }
        return "만난 글자"
    }

    public static func meaning(for token: Token) -> String? {
        if let entry = lookup(token.surface) { return entry.meaning }
        if token.surface.count == 1, let hit = kanji[token.surface] { return hit.1 }
        return nil
    }

    public static func reading(for token: Token) -> String {
        if !token.reading.isEmpty, token.reading != token.surface { return token.reading }
        if let entry = lookup(token.surface) { return entry.reading }
        return token.surface
    }
}
