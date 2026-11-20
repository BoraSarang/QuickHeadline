import Foundation

public struct ParsedSourceURL: Sendable, Equatable {
    public var kind: Source.Kind
    public var canonicalURL: URL
    public var rssURL: URL?
    public var language: ContentLanguage
    public var suggestedTitle: String
    public var suggestedCategory: String

    public init(
        kind: Source.Kind,
        canonicalURL: URL,
        rssURL: URL?,
        language: ContentLanguage,
        suggestedTitle: String,
        suggestedCategory: String
    ) {
        self.kind = kind
        self.canonicalURL = canonicalURL
        self.rssURL = rssURL
        self.language = language
        self.suggestedTitle = suggestedTitle
        self.suggestedCategory = suggestedCategory
    }
}

/// note.com 주소는 기존 규칙을 따르고, 그 밖의 주소는 RSS/단일 글로 판별한다.
public enum SourceURLParser {
    public static func parse(_ raw: String) -> ParsedSourceURL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let note = NoteURLParser.parse(trimmed) {
            let language = ContentLanguage.japanese
            let title: String
            let category: String
            switch note.kind {
            case .hashtag:
                title = "#\(note.hashtag ?? "")"
                category = note.hashtag ?? SeedSources.categories.first?.name ?? "旅行"
            case .magazine:
                title = "\(note.creator ?? note.magazineID ?? "note") 매거진"
                category = SeedSources.categories.first?.name ?? "旅行"
            case .creator:
                title = note.creator ?? "note"
                category = SeedSources.categories.first?.name ?? "旅行"
            case .article:
                title = "개별 글"
                category = SeedSources.categories.first?.name ?? "旅行"
            }
            return ParsedSourceURL(
                kind: map(note.kind),
                canonicalURL: note.canonicalURL,
                rssURL: note.rssURL,
                language: language,
                suggestedTitle: title,
                suggestedCategory: category
            )
        }

        var value = trimmed
        if !value.lowercased().hasPrefix("http") { value = "https://" + value }
        guard var components = URLComponents(string: value), let host = components.host?.lowercased() else {
            return nil
        }
        components.fragment = nil
        guard let url = components.url else { return nil }

        let path = components.path.lowercased()
        let looksLikeFeed = path.hasSuffix(".rss")
            || path.hasSuffix(".xml")
            || path.hasSuffix("/rss")
            || path.hasSuffix("/feed")
            || path.hasSuffix("/atom")
            || path.contains("/rss/")
            || host.hasPrefix("feeds.")
            || host.hasPrefix("feed.")

        if looksLikeFeed {
            let preset = preset(for: host, path: path)
            return ParsedSourceURL(
                kind: .feed,
                canonicalURL: url,
                rssURL: url,
                language: .english,
                suggestedTitle: preset.title,
                suggestedCategory: preset.category
            )
        }

        let preset = preset(for: host, path: path)
        return ParsedSourceURL(
            kind: .article,
            canonicalURL: url,
            rssURL: nil,
            language: .english,
            suggestedTitle: preset.title,
            suggestedCategory: preset.category
        )
    }

    private static func map(_ kind: ParsedNoteURL.Kind) -> Source.Kind {
        switch kind {
        case .creator: return .creator
        case .magazine: return .magazine
        case .hashtag: return .hashtag
        case .article: return .article
        }
    }

    private static func preset(for host: String, path: String) -> (title: String, category: String) {
        if host.contains("theguardian.com") {
            if path.contains("/travel") { return ("The Guardian Travel", "Travel") }
            if path.contains("/lifeandstyle") { return ("The Guardian Life", "Life") }
            if path.contains("/culture") { return ("The Guardian Culture", "Culture") }
            return ("The Guardian", "News")
        }
        if host.contains("bbci.co.uk") || host.contains("bbc.co.uk") {
            if path.contains("entertainment") { return ("BBC Entertainment & Arts", "Culture") }
            if path.contains("travel") { return ("BBC Travel", "Travel") }
            if path.contains("worklife") { return ("BBC Worklife", "Life") }
            return ("BBC News", "News")
        }
        if host.contains("npr.org") {
            if path.contains("1008") { return ("NPR Culture", "Culture") }
            return ("NPR", "News")
        }
        let name = host.replacingOccurrences(of: "www.", with: "")
        return (name, "News")
    }
}
