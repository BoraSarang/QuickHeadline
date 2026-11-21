import Foundation

/// Extra orders that are still natural for the same sentence. The original
/// order is always first. Variants stay deliberately conservative: a time word
/// may move to the front (Japanese) or a leading/trailing time adverb may move
/// to the other end (English). Nothing is invented.
public enum SentenceVariants {
    private static let japaneseTimeWords: Set<String> = [
        "今日", "昨日", "明日", "今朝", "毎日", "先週", "来週", "今週",
        "先月", "来月", "去年", "今年", "朝", "夜", "週末", "今",
        "いつも", "時々", "たまに", "午前", "午後", "毎朝", "毎晩"
    ]

    private static let englishTimeWords: Set<String> = [
        "today", "yesterday", "tomorrow", "now", "tonight", "later", "soon",
        "sometimes", "usually", "often", "always", "already", "still"
    ]

    public static func acceptedOrders(
        tokens: [String],
        language: ContentLanguage
    ) -> [[Int]] {
        let count = tokens.count
        guard count > 1 else { return [Array(0..<count)] }

        var orders: [[Int]] = [Array(0..<count)]
        var seen = Set<[Int]>([orders[0]])

        func add(_ order: [Int]) {
            guard order.count == count, seen.insert(order).inserted else { return }
            orders.append(order)
        }

        switch language {
        case .japanese:
            for (index, token) in tokens.enumerated() where index > 0 {
                guard japaneseTimeWords.contains(core(token)) else { continue }
                var order = Array(0..<count)
                let moved = order.remove(at: index)
                order.insert(moved, at: 0)
                add(order)
            }
        case .english:
            if let first = tokens.first, englishTimeWords.contains(core(first).lowercased()) {
                var order = Array(0..<count)
                let moved = order.removeFirst()
                order.append(moved)
                add(order)
            }
            if let last = tokens.last, englishTimeWords.contains(core(last).lowercased()) {
                var order = Array(0..<count)
                let moved = order.removeLast()
                order.insert(moved, at: 0)
                add(order)
            }
        }
        return orders
    }

    private static func core(_ token: String) -> String {
        token.trimmingCharacters(
            in: CharacterSet.punctuationCharacters
                .union(.symbols)
                .union(.whitespacesAndNewlines)
        )
    }
}
