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
    public static func extract(html: String, url: URL) -> ExtractedArticle {
        let meta = jsonLD(in: html)
        let ogTitle = metaContent(html, property: "og:title")
        let ogDescription = metaContent(html, property: "og:description") ?? metaContent(html, name: "description") ?? ""
        let rawTitle = (meta["headline"] as? String) ?? ogTitle ?? ""
        let title = cleanTitle(rawTitle)
        let author = ((meta["author"] as? [String: Any])?["name"] as? String) ?? ""
        let dateString = meta["datePublished"] as? String
        let publishedAt = dateString.flatMap(parseISO8601)
        let imageURL = ((meta["image"] as? [String: Any])?["url"] as? String) ?? metaContent(html, property: "og:image")
        let isPaid = (meta["isAccessibleForFree"] as? Bool) == false

        var body = extractBody(html)
        if body.isEmpty {
            body = SentenceSplitter.normalize(stripTags(ogDescription))
        }
        if body.isEmpty {
            body = SentenceSplitter.normalize(stripTags(ogDescription.isEmpty ? ogTitle ?? "" : ogDescription))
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
        guard let marker = html.range(of: "id=\"note-body\"") ?? html.range(of: "id='note-body'") else {
            return ""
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
            // Skip note UI / caption-only noise.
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
            if let dict = object as? [String: Any] {
                if let graph = dict["@graph"] as? [[String: Any]] {
                    if let post = graph.first(where: { ($0["@type"] as? String) == "BlogPosting" }) {
                        return post
                    }
                }
                if (dict["@type"] as? String) == "BlogPosting" { return dict }
            }
        }
        return [:]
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
        if let range = title.range(of: "｜") {
            title = String(title[..<range.lowerBound])
        } else if let range = title.range(of: " | ") {
            title = String(title[..<range.lowerBound])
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
