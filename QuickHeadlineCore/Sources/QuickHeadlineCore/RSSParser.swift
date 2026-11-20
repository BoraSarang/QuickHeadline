import Foundation

public struct FeedItem: Sendable, Hashable {
    public var title: String
    public var link: String
    public var publishedAt: Date
    public var summaryHTML: String
    public var thumbnailURL: String?
    public var creator: String?

    public init(title: String, link: String, publishedAt: Date, summaryHTML: String = "", thumbnailURL: String? = nil, creator: String? = nil) {
        self.title = title
        self.link = link
        self.publishedAt = publishedAt
        self.summaryHTML = summaryHTML
        self.thumbnailURL = thumbnailURL
        self.creator = creator
    }
}

/// RSS 2.0과 Atom을 모두 읽는다. Guardian/BBC/NPR은 RSS 2.0이고,
/// 사용자가 임의 피드를 추가할 수 있으므로 Atom entry도 지원한다.
public final class RSSParser: NSObject, XMLParserDelegate {
    private var items: [FeedItem] = []
    private var inItem = false
    private var inAuthor = false
    private var currentTitle = ""
    private var currentLink = ""
    private var currentDate = ""
    private var currentDescription = ""
    private var currentCreator = ""
    private var currentThumbnail: String?
    private var buffer = ""

    private let dateFormatters: [DateFormatter] = {
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss Z",
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
            "yyyy-MM-dd'T'HH:mm:ssXXXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX"
        ]
        return formats.map { format in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(secondsFromGMT: 0)
            f.dateFormat = format
            return f
        }
    }()

    public static func parse(data: Data) -> [FeedItem] {
        let delegate = RSSParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        parser.parse()
        return delegate.items
    }

    public func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let full = (qName ?? elementName).lowercased()
        let name = (elementName.split(separator: ":").last.map(String.init) ?? elementName).lowercased()
        buffer = ""

        if name == "item" || name == "entry" {
            inItem = true
            inAuthor = false
            currentTitle = ""
            currentLink = ""
            currentDate = ""
            currentDescription = ""
            currentCreator = ""
            currentThumbnail = nil
            return
        }

        guard inItem else { return }

        if name == "author" {
            inAuthor = true
        }
        if name == "link" {
            if let href = attributeDict["href"], !href.isEmpty {
                let rel = (attributeDict["rel"] ?? "alternate").lowercased()
                if rel == "alternate" || rel.isEmpty {
                    currentLink = href
                }
            }
        }
        if name == "thumbnail" || name == "content" {
            if let url = attributeDict["url"],
               full.contains("media") || (attributeDict["medium"] ?? "") == "image" || name == "thumbnail" {
                currentThumbnail = url
            }
        }
        if name == "enclosure", let url = attributeDict["url"],
           (attributeDict["type"] ?? "").hasPrefix("image") {
            currentThumbnail = url
        }
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    public func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let text = String(data: CDATABlock, encoding: .utf8) {
            buffer += text
        }
    }

    public func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let full = (qName ?? elementName).lowercased()
        let name = (elementName.split(separator: ":").last.map(String.init) ?? elementName).lowercased()
        let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)

        if inItem {
            if name == "author" { inAuthor = false }
            switch name {
            case "title":
                currentTitle = ArticleExtractor.decodeEntities(value)
            case "link":
                if !value.isEmpty, currentLink.isEmpty { currentLink = ArticleExtractor.decodeEntities(value) }
            case "guid", "id":
                if currentLink.isEmpty { currentLink = ArticleExtractor.decodeEntities(value) }
            case "pubdate", "published", "updated", "dc:date":
                if currentDate.isEmpty { currentDate = value }
            case "description", "summary":
                if currentDescription.isEmpty { currentDescription = value }
            case "encoded":
                // content:encoded — elementName은 "encoded"로 들어온다.
                if full.contains("content:encoded"), !value.isEmpty { currentDescription = value }
            case "content":
                if full.contains("content:encoded"), !value.isEmpty { currentDescription = value }
            case "creator":
                if currentCreator.isEmpty { currentCreator = ArticleExtractor.decodeEntities(value) }
            case "name":
                if inAuthor, currentCreator.isEmpty { currentCreator = ArticleExtractor.decodeEntities(value) }
            default:
                break
            }
        }

        if name == "item" || name == "entry", inItem {
            inItem = false
            if !currentTitle.isEmpty, !currentLink.isEmpty {
                let date = parseDate(currentDate) ?? Date()
                items.append(FeedItem(
                    title: currentTitle,
                    link: currentLink,
                    publishedAt: date,
                    summaryHTML: currentDescription,
                    thumbnailURL: currentThumbnail,
                    creator: currentCreator.isEmpty ? nil : currentCreator
                ))
            }
        }
        buffer = ""
    }

    private func parseDate(_ value: String) -> Date? {
        guard !value.isEmpty else { return nil }
        for formatter in dateFormatters {
            if let date = formatter.date(from: value) { return date }
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: value) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: value)
    }
}
