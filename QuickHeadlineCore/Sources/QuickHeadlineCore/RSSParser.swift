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

public final class RSSParser: NSObject, XMLParserDelegate {
    private var items: [FeedItem] = []
    private var inItem = false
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
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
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
        let name = (elementName.split(separator: ":").last.map(String.init) ?? elementName).lowercased()
        buffer = ""
        if name == "item" {
            inItem = true
            currentTitle = ""
            currentLink = ""
            currentDate = ""
            currentDescription = ""
            currentCreator = ""
            currentThumbnail = nil
        }
        if inItem {
            if name == "thumbnail", let url = attributeDict["url"] {
                currentThumbnail = url
            }
            if name == "enclosure", let url = attributeDict["url"],
               (attributeDict["type"] ?? "").hasPrefix("image") {
                currentThumbnail = url
            }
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
        let name = (elementName.split(separator: ":").last.map(String.init) ?? elementName).lowercased()
        let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if inItem {
            switch name {
            case "title": currentTitle = ArticleExtractor.decodeEntities(value)
            case "link": if !value.isEmpty { currentLink = value }
            case "guid": if currentLink.isEmpty { currentLink = value }
            case "pubdate", "published", "updated": if currentDate.isEmpty { currentDate = value }
            case "description", "summary", "content:encoded": if currentDescription.isEmpty { currentDescription = value }
            case "creator", "author": if currentCreator.isEmpty { currentCreator = ArticleExtractor.decodeEntities(value) }
            default: break
            }
        }
        if name == "item", inItem {
            inItem = false
            if !currentTitle.isEmpty, !currentLink.isEmpty {
                let date = dateFormatters.compactMap { $0.date(from: currentDate) }.first ?? Date()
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
}
