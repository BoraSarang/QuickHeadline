import Foundation

public enum SeedSources {
    public struct Category: Sendable, Hashable {
        public var name: String
        public var tag: String
        public var symbol: String
    }

    public static let categories: [Category] = [
        Category(name: "旅行", tag: "旅行", symbol: "旅"),
        Category(name: "暮らし", tag: "暮らし", symbol: "暮"),
        Category(name: "食べ物", tag: "食べ物", symbol: "食"),
        Category(name: "エッセイ", tag: "エッセイ", symbol: "文"),
        Category(name: "マンガ", tag: "マンガ", symbol: "漫"),
        Category(name: "IT・仕事", tag: "IT", symbol: "仕")
    ]

    public static let englishCategories: [Category] = [
        Category(name: "Travel", tag: "Travel", symbol: "T"),
        Category(name: "Life", tag: "Life", symbol: "L"),
        Category(name: "Culture", tag: "Culture", symbol: "C"),
        Category(name: "News", tag: "News", symbol: "N")
    ]

    /// RSS는 2026-11-20 실측으로 200 응답을 확인한 주소만 넣는다.
    public static let englishFeeds: [Category] = [
        Category(name: "The Guardian Travel", tag: "https://www.theguardian.com/travel/rss", symbol: "T"),
        Category(name: "The Guardian Life", tag: "https://www.theguardian.com/lifeandstyle/rss", symbol: "L"),
        Category(name: "The Guardian Culture", tag: "https://www.theguardian.com/culture/rss", symbol: "C"),
        Category(name: "BBC News", tag: "https://feeds.bbci.co.uk/news/rss.xml", symbol: "N"),
        Category(name: "BBC Entertainment & Arts", tag: "https://feeds.bbci.co.uk/news/entertainment_and_arts/rss.xml", symbol: "C"),
        Category(name: "NPR Culture", tag: "https://feeds.npr.org/1008/rss.xml", symbol: "C")
    ]

    public static func categories(for language: ContentLanguage) -> [Category] {
        switch language {
        case .japanese: return categories
        case .english: return englishCategories
        }
    }

    public static func defaultSources() -> [Source] {
        let japanese = categories.map { category in
            Source(
                kind: .hashtag,
                url: "https://note.com/hashtag/\(category.tag)",
                title: category.name,
                category: category.name,
                isEnabled: false,
                language: .japanese
            )
        }
        let english = englishFeeds.map { feed in
            Source(
                kind: .feed,
                url: feed.tag,
                title: feed.name,
                category: englishCategory(for: feed),
                isEnabled: false,
                language: .english
            )
        }
        return japanese + english
    }

    public static func source(for category: String, language: ContentLanguage = .japanese) -> Source? {
        defaultSources().first { $0.category == category && $0.language == language }
    }

    private static func englishCategory(for feed: Category) -> String {
        switch feed.name {
        case "The Guardian Travel": return "Travel"
        case "The Guardian Life": return "Life"
        case "The Guardian Culture", "BBC Entertainment & Arts", "NPR Culture": return "Culture"
        default: return "News"
        }
    }
}

public enum SampleContent {
    private struct Line {
        var text: String
        var reading: String
        var meaning: String
    }

    public static func makeArticles() -> [Article] {
        [
            article(
                key: "sample-kyoto",
                title: "京都で、ひとり旅",
                titleReading: "きょうとで、ひとりたび",
                titleMeaning: "교토에서, 혼자 여행",
                author: "はるか",
                category: "旅行",
                hoursAgo: 2,
                lines: [
                    Line(text: "京都の朝は、少し静かでした。", reading: "きょうとのあさは、すこししずかでした。", meaning: "교토의 아침은, 조금 조용했습니다."),
                    Line(text: "喫茶店の窓から、ゆっくりと光が入ってきます。", reading: "きっさてんのまどから、ゆっくりとひかりがはいってきます。", meaning: "찻집 창문으로, 천천히 빛이 들어옵니다."),
                    Line(text: "私は、熱いコーヒーを一口だけ飲みました。", reading: "わたしは、あついこーひーをひとくちだけのみました。", meaning: "나는, 뜨거운 커피를 한 모금만 마셨습니다."),
                    Line(text: "今日は、このままここで本を読もうと思います。", reading: "きょうは、このままここでほんをよもうとおもいます。", meaning: "오늘은, 이대로 여기서 책을 읽으려고 합니다."),
                    Line(text: "観光地は、少し歩けばすぐに着きます。", reading: "かんこうちは、すこしあるけばすぐにつきます。", meaning: "관광지는, 조금 걸으면 금방 도착합니다."),
                    Line(text: "けれど、いちばん好きなのは、この静かな時間です。", reading: "けれど、いちばんすきなのは、このしずかなじかんです。", meaning: "하지만, 가장 좋아하는 것은, 이 조용한 시간입니다.")
                ]
            ),
            article(
                key: "sample-breakfast",
                title: "朝ごはんは、喫茶店で",
                titleReading: "あさごはんは、きっさてんで",
                titleMeaning: "아침은, 찻집에서",
                author: "ふみの",
                category: "食べ物",
                hoursAgo: 4,
                lines: [
                    Line(text: "朝ごはんは、喫茶店で食べることにしました。", reading: "あさごはんは、きっさてんでたべることにしました。", meaning: "아침은, 찻집에서 먹기로 했습니다."),
                    Line(text: "トーストと、ゆでたまご、それからコーヒーを頼みます。", reading: "とーすとと、ゆでたまご、それからこーひーをたのみます。", meaning: "토스트와, 삶은 달걀, 그리고 커피를 주문합니다."),
                    Line(text: "店の人は、静かに笑って「少々お待ちください」と言いました。", reading: "みせのひとは、しずかにわらって「しょうしょうおまちください」といいました。", meaning: "가게 사람은, 조용히 웃으며 \"잠시만 기다려 주세요\"라고 말했습니다."),
                    Line(text: "窓の外では、学生が急いで駅へ向かっています。", reading: "まどのそとでは、がくせいがいそいでえきへむかっています。", meaning: "창밖에서는, 학생이 서둘러 역으로 향하고 있습니다."),
                    Line(text: "パンは、少し焦げていて、それがおいしかったです。", reading: "ぱんは、すこしこげていて、それがおいしかったです。", meaning: "빵은, 조금 탔는데, 그것이 맛있었습니다."),
                    Line(text: "今日も、いい一日になりそうです。", reading: "きょうも、いいいちにちになりそうです。", meaning: "오늘도, 좋은 하루가 될 것 같습니다.")
                ]
            ),
            article(
                key: "sample-night",
                title: "静かな夜の過ごし方",
                titleReading: "しずかなよるのすごしかた",
                titleMeaning: "조용한 밤을 보내는 방법",
                author: "さき",
                category: "暮らし",
                hoursAgo: 8,
                lines: [
                    Line(text: "夜の街は、昼より少しだけゆっくりと動いています。", reading: "よるのまちは、ひるよりすこしだけゆっくりとうごいています。", meaning: "밤의 거리는, 낮보다 조금만 더 천천히 움직이고 있습니다."),
                    Line(text: "家に帰って、お茶をいれて、窓を開けました。", reading: "いえにかえって、おちゃをいれて、まどをあけました。", meaning: "집에 돌아와, 차를 우리고, 창문을 열었습니다."),
                    Line(text: "遠くから、電車の音が聞こえます。", reading: "とおくから、でんしゃのおとがきこえます。", meaning: "멀리서, 전철 소리가 들립니다."),
                    Line(text: "今日あったことを、ノートに少しだけ書きました。", reading: "きょうあったことを、のーとにすこしだけかきました。", meaning: "오늘 있었던 일을, 노트에 조금만 썼습니다."),
                    Line(text: "書くことで、心が少し軽くなります。", reading: "かくことで、こころがすこしかるくなります。", meaning: "쓰는 것으로, 마음이 조금 가벼워집니다."),
                    Line(text: "明日も、きっと静かな朝が来るでしょう。", reading: "あしたも、きっとしずかなあさがくるでしょう。", meaning: "내일도, 분명 조용한 아침이 올 것입니다.")
                ]
            ),
            article(
                key: "sample-notebook",
                title: "小さなノートをはじめる",
                titleReading: "ちいさなのーとをはじめる",
                titleMeaning: "작은 노트를 시작하기",
                author: "ゆう",
                category: "エッセイ",
                hoursAgo: 16,
                lines: [
                    Line(text: "新しいノートを買いました。表紙は、落ち着いた青です。", reading: "あたらしいのーとをかいました。ひょうしは、おちついたあおです。", meaning: "새 노트를 샀습니다. 표지는, 차분한 파란색입니다."),
                    Line(text: "最初のページには、今日の日付だけを書きました。", reading: "さいしょのぺーじには、きょうのひづけだけをかきました。", meaning: "첫 페이지에는, 오늘 날짜만 썼습니다."),
                    Line(text: "何かを始めるとき、準備だけで満足してしまうことがあります。", reading: "なにかをはじめるとき、じゅんびだけでまんぞくしてしまうことがあります。", meaning: "무언가를 시작할 때, 준비만으로 만족해 버리는 일이 있습니다."),
                    Line(text: "だから、今日は一行だけ書くことにしました。", reading: "だから、きょうはいちぎょうだけかくことにしました。", meaning: "그래서, 오늘은 한 줄만 쓰기로 했습니다."),
                    Line(text: "一行でも、昨日の私より少し進んでいます。", reading: "いちぎょうでも、きのうのわたしよりすこしすすんでいます。", meaning: "한 줄이라도, 어제의 나보다 조금 앞으로 나아가고 있습니다.")
                ]
            ),
            article(
                key: "sample-packing",
                title: "旅の支度は、少なく",
                titleReading: "たびのしたくは、すくなく",
                titleMeaning: "여행 준비는, 적게",
                author: "みな",
                category: "旅行",
                hoursAgo: 26,
                lines: [
                    Line(text: "旅の支度は、いつもより少なくするようにしています。", reading: "たびのしたくは、いつもよりすくなくするようにしています。", meaning: "여행 준비는, 평소보다 적게 하도록 하고 있습니다."),
                    Line(text: "荷物が少ないと、歩くのが楽になります。", reading: "にもつがすくないと、あるくのがらくになります。", meaning: "짐이 적으면, 걷는 것이 편해집니다."),
                    Line(text: "今回は、本を一冊だけ持って行きます。", reading: "こんかいは、ほんをいっさつだけもっていきます。", meaning: "이번에는, 책을 한 권만 가지고 갑니다."),
                    Line(text: "電車の中で読む時間が、いちばんの楽しみです。", reading: "でんしゃのなかでよむじかんが、いちばんのたのしみです。", meaning: "전철 안에서 읽는 시간이, 가장 큰 즐거움입니다."),
                    Line(text: "帰ってきたら、また次の旅を考えます。", reading: "かえってきたら、またつぎのたびをかんがえます。", meaning: "돌아오면, 다시 다음 여행을 생각합니다.")
                ]
            ),
            article(
                key: "sample-coffee",
                title: "コーヒーと、朝の光",
                titleReading: "こーひーと、あさのひかり",
                titleMeaning: "커피와, 아침의 빛",
                author: "あかり",
                category: "食べ物",
                hoursAgo: 40,
                lines: [
                    Line(text: "朝、コーヒーをいれる音で目が覚めました。", reading: "あさ、こーひーをいれるおとでめがさめました。", meaning: "아침, 커피를 내리는 소리에 잠에서 깼습니다."),
                    Line(text: "カーテンの隙間から、細い光が入ってきます。", reading: "かーてんのすきまから、ほそいひかりがはいってきます。", meaning: "커튼 사이로, 가느다란 빛이 들어옵니다."),
                    Line(text: "今日は、少し遠回りして会社へ行こうと思います。", reading: "きょうは、すこしとおまわりしてかいしゃへいこうとおもいます。", meaning: "오늘은, 조금 멀리 돌아서 회사에 가려고 합니다."),
                    Line(text: "知らない道を歩くと、小さな発見があります。", reading: "しらないみちをあるくと、ちいさなはっけんがあります。", meaning: "모르는 길을 걸으면, 작은 발견이 있습니다."),
                    Line(text: "そんな朝が、私は好きです。", reading: "そんなあさが、わたしはすきです。", meaning: "그런 아침이, 나는 좋습니다.")
                ]
            )
        ]
    }

    private static func article(
        key: String,
        title: String,
        titleReading: String,
        titleMeaning: String,
        author: String,
        category: String,
        hoursAgo: Double,
        lines: [Line]
    ) -> Article {
        let sentences = lines.enumerated().map { index, line in
            Sentence(
                index: index,
                text: line.text,
                reading: line.reading,
                meaning: line.meaning,
                tokens: FuriganaEngine.tokenize(line.text)
            )
        }
        return Article(
            noteKey: key,
            title: title,
            titleReading: titleReading,
            titleMeaning: titleMeaning,
            author: author,
            url: "https://note.com/hashtag/\(category)",
            publishedAt: Date().addingTimeInterval(-hoursAgo * 3600),
            sentences: sentences,
            category: category,
            isSample: true,
            initialPercent: nil,
            currentPercent: 0
        )
    }
}
