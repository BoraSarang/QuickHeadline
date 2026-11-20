import Foundation

public struct ParsedNoteURL: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case creator, magazine, hashtag, article
    }

    public var kind: Kind
    public var canonicalURL: URL
    public var rssURL: URL?
    public var creator: String?
    public var magazineID: String?
    public var hashtag: String?
    public var noteKey: String?

    public init(kind: Kind, canonicalURL: URL, rssURL: URL?, creator: String? = nil, magazineID: String? = nil, hashtag: String? = nil, noteKey: String? = nil) {
        self.kind = kind
        self.canonicalURL = canonicalURL
        self.rssURL = rssURL
        self.creator = creator
        self.magazineID = magazineID
        self.hashtag = hashtag
        self.noteKey = noteKey
    }
}

public enum NoteURLParser {
    public static func parse(_ raw: String) -> ParsedNoteURL? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if !value.lowercased().hasPrefix("http") {
            value = "https://" + value
        }
        if value.lowercased().hasSuffix("/rss") {
            value = String(value.dropLast(4))
        }
        guard var components = URLComponents(string: value) else { return nil }
        components.query = nil
        components.fragment = nil
        guard let host = components.host?.lowercased(),
              host == "note.com" || host == "www.note.com" else { return nil }

        let parts = components.path.split(separator: "/").map(String.init)
        guard !parts.isEmpty else { return nil }

        if parts[0] == "hashtag", parts.count >= 2 {
            let tag = parts[1].removingPercentEncoding ?? parts[1]
            guard !tag.isEmpty, tag != "search" else { return nil }
            var canonical = URLComponents()
            canonical.scheme = "https"
            canonical.host = "note.com"
            canonical.path = "/hashtag/\(tag)"
            var rss = canonical
            rss.path = "/hashtag/\(tag)/rss"
            return ParsedNoteURL(kind: .hashtag, canonicalURL: canonical.url!, rssURL: rss.url, hashtag: tag)
        }

        if parts[0] == "search" || parts[0] == "api" { return nil }
        let creator = parts[0]
        guard !creator.isEmpty else { return nil }

        if parts.count >= 3, parts[1] == "m" {
            let magazine = parts[2]
            var canonical = URLComponents()
            canonical.scheme = "https"
            canonical.host = "note.com"
            canonical.path = "/\(creator)/m/\(magazine)"
            var rss = canonical
            rss.path = "/\(creator)/m/\(magazine)/rss"
            return ParsedNoteURL(kind: .magazine, canonicalURL: canonical.url!, rssURL: rss.url, creator: creator, magazineID: magazine)
        }

        if parts.count >= 3, parts[1] == "n" {
            let key = parts[2]
            var canonical = URLComponents()
            canonical.scheme = "https"
            canonical.host = "note.com"
            canonical.path = "/\(creator)/n/\(key)"
            return ParsedNoteURL(kind: .article, canonicalURL: canonical.url!, rssURL: nil, creator: creator, noteKey: key)
        }

        var canonical = URLComponents()
        canonical.scheme = "https"
        canonical.host = "note.com"
        canonical.path = "/\(creator)"
        var rss = canonical
        rss.path = "/\(creator)/rss"
        return ParsedNoteURL(kind: .creator, canonicalURL: canonical.url!, rssURL: rss.url, creator: creator)
    }
}
