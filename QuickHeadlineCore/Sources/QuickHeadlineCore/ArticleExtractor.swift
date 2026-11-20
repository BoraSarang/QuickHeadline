import Foundation

public struct ExtractedArticle: Sendable {
    public var title: String
    public var author: String
    public var publishedAt: Date?
    public var imageURL: String?
    public var body: String
    public var isPaid: Bool
    public var summary: String

    public init(title: String, author: String, publishedAt: Date?, imageURL: String?, body: String, isPaid: Bool, summary: String = "") {
        self.title = title
        self.author = author
        self.publishedAt = publishedAt
        self.imageURL = imageURL
        self.body = body
        self.isPaid = isPaid
        self.summary = summary
    }
}

public enum ArticleExtractor {
    private static let articleTypes: Set<String> = [
        "BlogPosting", "NewsArticle", "ReportageNewsArticle", "Article",
        "AnalysisNewsArticle", "OpinionNewsArticle", "ReviewNewsArticle",
        "BackgroundNewsArticle", "TechArticle", "ScholarlyArticle"
    ]

    public static func extract(html: String, url: URL) -> ExtractedArticle {
        let meta = jsonLD(in: html)
        let ogTitle = metaContent(html, property: "og:title")
        let ogDescription = metaContent(html, property: "og:description") ?? metaContent(html, name: "description") ?? ""
        let rawTitle = (meta["headline"] as? String) ?? ogTitle ?? ""
        let title = cleanTitle(rawTitle)
        let author = authorName(meta["author"])
        let dateString = meta["datePublished"] as? String
        let publishedAt = dateString.flatMap(parseISO8601)
        let imageURL = imageURL(meta["image"]) ?? metaContent(html, property: "og:image")
        let isPaid = (meta["isAccessibleForFree"] as? Bool) == false

        var body = extractBody(html)
        if body.isEmpty {
            body = SentenceSplitter.normalize(stripTags(ogDescription))
        }
        if body.isEmpty {
            body = SentenceSplitter.normalize(stripTags(ogTitle ?? ""))
        }

        return ExtractedArticle(
            title: title.isEmpty ? (url.lastPathComponent) : title,
            author: author,
            publishedAt: publishedAt,
            imageURL: imageURL,
            body: body,
            isPaid: isPaid,
            summary: stripTags(ogDescription)
        )
    }

    // MARK: - Body

    private static func extractBody(_ html: String) -> String {
        if let note = extractNoteBody(html) { return note }
        if let story = extractStoryTextBody(html) { return story }
        let scope = articleScope(html)
        guard !scope.isEmpty else { return "" }
        let pattern = "<(p|h2|h3|li|blockquote)\\b[^>]*>(.*?)</\\1>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return ""
        }
        let ns = scope as NSString
        let matches = regex.matches(in: scope, range: NSRange(location: 0, length: ns.length))
        var blocks: [String] = []
        var total = 0
        for match in matches {
            guard match.numberOfRanges >= 3 else { continue }
            var inner = ns.substring(with: match.range(at: 2))
            inner = inner.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
            inner = inner.replacingOccurrences(of: "</p>", with: "\n")
            var text = stripTags(inner)
            text = SentenceSplitter.normalize(text)
            if text.count < 2 { continue }
            if isNoise(text, html: inner) { continue }
            let isListItem = ns.substring(with: match.range(at: 1)).lowercased() == "li"
            if isListItem, !text.hasPrefix("・") { text = "・" + text }
            blocks.append(text)
            total += text.count
            if blocks.count >= 60 || total > 12_000 { break }
        }
        return blocks.joined(separator: "\n")
    }

    /// note.com은 본문 컨테이너가 명확하다. 있으면 그 경로를 우선한다.
    private static func extractNoteBody(_ html: String) -> String? {
        guard let marker = html.range(of: "id=\"note-body\"") ?? html.range(of: "id='note-body'") else {
            return nil
        }
        let tail = String(html[marker.upperBound...])
        let end = tail.range(of: "</article>")?.lowerBound ?? tail.index(tail.startIndex, offsetBy: min(tail.count, 180_000))
        let scope = String(tail[..<end])
        let pattern = "<(p|h2|h3|li|blockquote)\\b[^>]*>(.*?)</\\1>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return ""
        }
        let ns = scope as NSString
        let matches = regex.matches(in: scope, range: NSRange(location: 0, length: ns.length))
        var blocks: [String] = []
        var total = 0
        for match in matches {
            guard match.numberOfRanges >= 3 else { continue }
            var inner = ns.substring(with: match.range(at: 2))
            inner = inner.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
            inner = inner.replacingOccurrences(of: "</p>", with: "\n")
            var text = stripTags(inner)
            text = SentenceSplitter.normalize(text)
            if text.count < 2 { continue }
            if text.hasPrefix("この記事が気に入ったら") || text.hasPrefix("noteで") { continue }
            if text.count < 8, !text.contains("。"), !text.contains("、") { continue }
            let isListItem = ns.substring(with: match.range(at: 1)).lowercased() == "li"
            if isListItem { text = "・" + text }
            blocks.append(text)
            total += text.count
            if blocks.count >= 40 || total > 9_000 { break }
        }
        return blocks.joined(separator: "\n")
    }

    /// NPR은 본문이 첫 `<article>` 밖의 `#storytext`에 있다. 오디오 모듈
    /// `<article>`을 먼저 집으면 iframe 한 줄만 남으므로 storytext를 우선한다.
    /// 요약만 있는 회차는 이어지는 `class="transcript storytext"`를 쓴다.
    private static func extractStoryTextBody(_ html: String) -> String? {
        guard let marker = html.range(of: "id=\"storytext\"") ?? html.range(of: "id='storytext'") else {
            return nil
        }
        guard let open = html.range(of: "<div", options: .backwards, range: html.startIndex..<marker.lowerBound)?.lowerBound,
              let inner = balancedDivContent(html, start: open) else {
            return nil
        }
        let story = paragraphs(in: inner, maxBlocks: 60, maxChars: 12_000)
        if story.count >= 600 { return story }
        if let transcript = extractTranscriptBody(html) { return transcript }
        return story
    }

    /// NPR 인터뷰 회차의 대본. `<p><p>`처럼 닫히지 않은 태그가 많아
    /// 문단 정규식 대신 `<p>`를 줄바꿈으로 바꿔 읽는다.
    private static func extractTranscriptBody(_ html: String) -> String? {
        guard let marker = html.range(of: "class=\"transcript storytext\"")
                ?? html.range(of: "class='transcript storytext'") else {
            return nil
        }
        guard let open = html.range(of: "<div", options: .backwards, range: html.startIndex..<marker.lowerBound)?.lowerBound,
              let inner = balancedDivContent(html, start: open) else {
            return nil
        }
        var text = inner.replacingOccurrences(
            of: "<p\\b[^>]*>", with: "\n", options: [.regularExpression, .caseInsensitive]
        )
        text = text.replacingOccurrences(
            of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive]
        )
        text = stripTags(text)
        let lines = text.components(separatedBy: .newlines)
            .map { SentenceSplitter.normalize($0) }
            .filter { !$0.isEmpty && !isNoise($0, html: "") }
        let body = lines.joined(separator: "\n")
        return body.count >= 400 ? String(body.prefix(12_000)) : nil
    }

    /// `start`의 `<div>`부터 중첩 깊이를 세어 바깥 div의 내용을 돌려준다.
    private static func balancedDivContent(_ html: String, start: String.Index) -> String? {
        guard let tagEnd = html.range(of: ">", range: start..<html.endIndex)?.upperBound else {
            return nil
        }
        let tail = String(html[tagEnd...])
        guard let openRegex = try? NSRegularExpression(pattern: "<div\\b", options: [.caseInsensitive]),
              let closeRegex = try? NSRegularExpression(pattern: "</div>", options: [.caseInsensitive]) else {
            return nil
        }
        let ns = tail as NSString
        let range = NSRange(location: 0, length: ns.length)
        let opens = openRegex.matches(in: tail, range: range).map(\.range.location)
        let closes = closeRegex.matches(in: tail, range: range).map(\.range.location)
        var depth = 1
        var openIndex = 0
        var closeIndex = 0
        while closeIndex < closes.count {
            let nextOpen = openIndex < opens.count ? opens[openIndex] : Int.max
            let nextClose = closes[closeIndex]
            if nextOpen < nextClose {
                depth += 1
                openIndex += 1
            } else {
                depth -= 1
                if depth == 0 {
                    return ns.substring(with: NSRange(location: 0, length: nextClose))
                }
                closeIndex += 1
            }
        }
        return nil
    }

    private static func paragraphs(in scope: String, maxBlocks: Int, maxChars: Int) -> String {
        let pattern = "<(p|h2|h3|li|blockquote)\\b[^>]*>(.*?)</\\1>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return ""
        }
        let ns = scope as NSString
        let matches = regex.matches(in: scope, range: NSRange(location: 0, length: ns.length))
        var blocks: [String] = []
        var total = 0
        for match in matches {
            guard match.numberOfRanges >= 3 else { continue }
            var inner = ns.substring(with: match.range(at: 2))
            inner = inner.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
            inner = inner.replacingOccurrences(of: "</p>", with: "\n")
            var text = stripTags(inner)
            text = SentenceSplitter.normalize(text)
            if text.count < 2 { continue }
            if isNoise(text, html: inner) { continue }
            let isListItem = ns.substring(with: match.range(at: 1)).lowercased() == "li"
            if isListItem, !text.hasPrefix("・") { text = "・" + text }
            blocks.append(text)
            total += text.count
            if blocks.count >= maxBlocks || total > maxChars { break }
        }
        return blocks.joined(separator: "\n")
    }

    /// `<article>` → `<main>` → `<body>` 순으로 본문 범위를 고른다.
    private static func articleScope(_ html: String) -> String {
        for tag in ["article", "main", "body"] {
            let open = "<\(tag)\\b[^>]*>"
            let close = "</\(tag)>"
            guard let openRegex = try? NSRegularExpression(pattern: open, options: [.caseInsensitive]),
                  let closeRegex = try? NSRegularExpression(pattern: close, options: [.caseInsensitive]) else { continue }
            let ns = html as NSString
            let full = NSRange(location: 0, length: ns.length)
            guard let start = openRegex.firstMatch(in: html, range: full),
                  let end = closeRegex.firstMatch(in: html, range: NSRange(location: start.range.upperBound,
                                                                       length: ns.length - start.range.upperBound)) else {
                continue
            }
            return ns.substring(with: NSRange(location: start.range.upperBound,
                                              length: end.range.location - start.range.upperBound))
        }
        return html
    }

    private static func isNoise(_ text: String, html: String) -> Bool {
        let lowered = text.lowercased()
        let prefixes = [
            "sign up", "subscribe", "newsletter", "advertisement", "related content",
            "related:", "more from", "share this", "follow us", "download the app",
            "get the latest", "this article is more than", "read more", "listen to",
            "watch:", "photograph:", "image caption", "image source", "copyright",
            "all rights reserved", "advertising", "supported by", "skip to content",
            "the guardian's", "most viewed", "reuse this content",
            "media caption", "video caption", "getty images", "this video can not be played",
            "published", "updated", "<iframe", "your support helps make our show possible",
            "sponsor-free feed"
        ]
        if prefixes.contains(where: { lowered.hasPrefix($0) }) { return true }
        // BBC의 메타데이터 스트립(visually-hidden "Published" + time)은 본문이 아니다.
        if html.contains("visually-hidden")
            || html.contains("MetadataStrip")
            || html.contains("MetadataContent")
            || html.contains("MetadataSnippet") {
            return true
        }
        if text.count < 12, !text.contains("."), !text.contains("!"), !text.contains("?"),
           !text.contains("。"), !text.contains("、") {
            return true
        }
        // 링크가 본문의 절반 이상이면 메뉴·카드 목록으로 본다.
        if let linkRegex = try? NSRegularExpression(pattern: "<a\\b[^>]*>(.*?)</a>", options: [.dotMatchesLineSeparators, .caseInsensitive]) {
            let ns = html as NSString
            let matches = linkRegex.matches(in: html, range: NSRange(location: 0, length: ns.length))
            let linkText = matches.reduce(0) { $0 + stripTags(ns.substring(with: $1.range(at: 1))).count }
            if text.count < 320, linkText > text.count * 3 / 5 { return true }
        }
        return false
    }

    // MARK: - Metadata

    private static func jsonLD(in html: String) -> [String: Any] {
        let pattern = "<script[^>]*type=\"application/ld\\+json\"[^>]*>(.*?)</script>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return [:]
        }
        let ns = html as NSString
        for match in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let json = ns.substring(with: match.range(at: 1))
            guard let data = json.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) else { continue }
            if let dict = object as? [String: Any], let found = articleObject(in: dict) {
                return found
            }
            if let array = object as? [[String: Any]] {
                for item in array {
                    if let found = articleObject(in: item) { return found }
                }
            }
        }
        return [:]
    }

    private static func articleObject(in dict: [String: Any]) -> [String: Any]? {
        if let graph = dict["@graph"] as? [[String: Any]] {
            for item in graph {
                if isArticleType(item["@type"]) { return item }
            }
        }
        if isArticleType(dict["@type"]) { return dict }
        return nil
    }

    private static func isArticleType(_ value: Any?) -> Bool {
        if let name = value as? String { return articleTypes.contains(name) }
        if let names = value as? [String] { return names.contains(where: articleTypes.contains) }
        return false
    }

    private static func authorName(_ value: Any?) -> String {
        if let name = value as? String { return name }
        if let dict = value as? [String: Any] {
            if let name = dict["name"] as? String { return name }
            if let list = dict["@list"] as? [[String: Any]],
               let name = list.compactMap({ $0["name"] as? String }).first {
                return name
            }
        }
        if let list = value as? [[String: Any]] {
            return list.compactMap { $0["name"] as? String }.joined(separator: ", ")
        }
        return ""
    }

    private static func imageURL(_ value: Any?) -> String? {
        if let url = value as? String { return url }
        if let dict = value as? [String: Any] {
            if let url = dict["url"] as? String { return url }
            if let url = dict["contentUrl"] as? String { return url }
        }
        if let list = value as? [[String: Any]] {
            return list.compactMap { $0["url"] as? String }.first
        }
        return nil
    }

    private static func metaContent(_ html: String, property: String? = nil, name: String? = nil) -> String? {
        let key = property != nil ? "property" : "name"
        let value = property ?? name ?? ""
        let escaped = NSRegularExpression.escapedPattern(for: value)
        let pattern = "<meta[^>]*\(key)=\"\(escaped)\"[^>]*content=\"([^\"]*)\"[^>]*>"
        let altPattern = "<meta[^>]*content=\"([^\"]*)\"[^>]*\(key)=\"\(escaped)\"[^>]*>"
        for p in [pattern, altPattern] {
            guard let regex = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]) else { continue }
            let ns = html as NSString
            if let match = regex.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)), match.numberOfRanges > 1 {
                return decodeEntities(ns.substring(with: match.range(at: 1)))
            }
        }
        return nil
    }

    private static func cleanTitle(_ raw: String) -> String {
        var title = raw
        for separator in ["｜", " | ", " - BBC", " - The Guardian", " : NPR"] {
            if let range = title.range(of: separator) {
                title = String(title[..<range.lowerBound])
                break
            }
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseISO8601(_ string: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: string) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: string)
    }

    // MARK: - HTML text

    public static func stripTags(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "<script[^>]*>.*?</script>", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<style[^>]*>.*?</style>", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = decodeEntities(s)
        s = s.replacingOccurrences(of: "\u{00A0}", with: " ")
        s = s.replacingOccurrences(of: "\u{200B}", with: "")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        let named: [String: String] = [
            "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'",
            "nbsp": " ", "hellip": "…", "mdash": "—", "ndash": "–",
            "ldquo": "\u{201C}", "rdquo": "\u{201D}", "lsquo": "\u{2018}", "rsquo": "\u{2019}",
            "middot": "·", "times": "×", "copy": "©", "reg": "®"
        ]
        var out = ""
        var i = text.startIndex
        while i < text.endIndex {
            let ch = text[i]
            if ch == "&", let semi = text[i...].firstIndex(of: ";"), text.distance(from: i, to: semi) <= 12 {
                let entity = String(text[text.index(after: i)..<semi])
                var decoded: String?
                if entity.hasPrefix("#x") || entity.hasPrefix("#X") {
                    if let value = UInt32(entity.dropFirst(2), radix: 16), let scalar = UnicodeScalar(value) {
                        decoded = String(Character(scalar))
                    }
                } else if entity.hasPrefix("#") {
                    if let value = UInt32(entity.dropFirst()), let scalar = UnicodeScalar(value) {
                        decoded = String(Character(scalar))
                    }
                } else if let value = named[entity.lowercased()] {
                    decoded = value
                }
                if let decoded {
                    out += decoded
                    i = text.index(after: semi)
                    continue
                }
            }
            out.append(ch)
            i = text.index(after: i)
        }
        return out
    }
}
