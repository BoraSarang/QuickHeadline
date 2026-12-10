import SwiftUI
import AppKit
import CoreText
import QuickHeadlineCore

// MARK: - Ruby text (titles, floating cards)

/// Draws Japanese with hiragana ruby above the kanji using CoreText.
/// SwiftUI has no ruby attribute, so this hosts a small AppKit view.
struct RubyText: NSViewRepresentable {
    var text: String
    var size: CGFloat
    var weight: NSFont.Weight = .semibold
    var showRuby: Bool = true
    var lineSpacing: CGFloat? = nil
    var alignment: NSTextAlignment = .left
    var maxLines: Int? = nil
    /// 지금 읽는 단어의 `text` 기준 UTF-16 범위. 제목 읽기 동기화에 쓴다.
    var highlightRange: NSRange? = nil

    func makeNSView(context: Context) -> RubyNSView {
        let view = RubyNSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateNSView(_ view: RubyNSView, context: Context) {
        view.update(
            text: text,
            size: size,
            weight: weight,
            showRuby: showRuby,
            lineSpacing: lineSpacing ?? max(4, size * 0.32),
            alignment: alignment,
            maxLines: maxLines,
            highlightRange: highlightRange
        )
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: RubyNSView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        let height = nsView.height(forWidth: width)
        return CGSize(width: width, height: height)
    }
}

final class RubyNSView: NSView {
    private var attributed = NSAttributedString()
    private var fontSize: CGFloat = 20
    private(set) var rubyAllowance: CGFloat = 12
    private var padding: CGFloat = 1
    private var maxLines: Int?
    private var lineSpacing: CGFloat = 6

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    func update(
        text: String,
        size: CGFloat,
        weight: NSFont.Weight,
        showRuby: Bool,
        lineSpacing: CGFloat,
        alignment: NSTextAlignment,
        maxLines: Int?,
        highlightRange: NSRange? = nil
    ) {
        fontSize = size
        self.lineSpacing = lineSpacing
        self.maxLines = maxLines
        rubyAllowance = showRuby ? ceil(size * 0.55) : 0
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping

        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let result = NSMutableAttributedString()
        let runs = showRuby ? FuriganaEngine.rubyRuns(for: text) : [RubyRun(text: text, ruby: nil)]
        for run in runs {
            let piece = NSMutableAttributedString(string: run.text)
            let fullRange = NSRange(location: 0, length: (run.text as NSString).length)
            piece.addAttribute(.font, value: font, range: fullRange)
            piece.addAttribute(.foregroundColor, value: NSColor.labelColor, range: fullRange)
            piece.addAttribute(.paragraphStyle, value: paragraph, range: fullRange)
            if let ruby = run.ruby, !ruby.isEmpty, showRuby {
                var annotations: [Unmanaged<CFString>?] = [
                    Unmanaged.passRetained(ruby as CFString), nil, nil, nil
                ]
                let annotation = CTRubyAnnotationCreate(.center, .none, 0.55, &annotations)
                annotations[0]?.release()
                piece.addAttribute(
                    NSAttributedString.Key(kCTRubyAnnotationAttributeName as String),
                    value: annotation,
                    range: fullRange
                )
            }
            result.append(piece)
        }
        if let highlightRange, highlightRange.length > 0 {
            let length = result.length
            let start = min(max(0, highlightRange.location), length)
            let end = min(length, max(start, highlightRange.location + highlightRange.length))
            if end > start {
                let range = NSRange(location: start, length: end - start)
                let gold = NSColor(QNColor.gold)
                result.addAttribute(
                    .backgroundColor,
                    value: gold.withAlphaComponent(0.20),
                    range: range
                )
                result.addAttribute(
                    .underlineStyle,
                    value: NSUnderlineStyle.single.rawValue,
                    range: range
                )
                result.addAttribute(
                    .underlineColor,
                    value: gold.withAlphaComponent(0.85),
                    range: range
                )
            }
        }
        attributed = result
        invalidateIntrinsicContentSize()
        needsDisplay = true
    }

    private func measure(_ width: CGFloat) -> NSRect {
        let usable = max(10, width - padding * 2)
        return attributed.boundingRect(
            with: NSSize(width: usable, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
    }

    private var cappedLineHeight: CGFloat {
        ceil(fontSize * 1.32 + lineSpacing)
    }

    func height(forWidth width: CGFloat) -> CGFloat {
        let rect = measure(width)
        var content = ceil(rect.height)
        if let maxLines {
            content = min(content, cappedLineHeight * CGFloat(maxLines))
        }
        return content + rubyAllowance + 4
    }

    override var intrinsicContentSize: NSSize {
        let width = bounds.width > 0 ? bounds.width : 400
        return NSSize(width: NSView.noIntrinsicMetric, height: height(forWidth: width))
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let rect = measure(bounds.width)
        var contentHeight = max(rect.height, bounds.height - rubyAllowance - 2)
        if let maxLines {
            contentHeight = min(contentHeight, cappedLineHeight * CGFloat(maxLines))
        }
        let drawRect = NSRect(
            x: padding,
            y: rubyAllowance + 2,
            width: max(10, bounds.width - padding * 2),
            height: contentHeight
        )
        attributed.draw(
            with: drawRect,
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
    }
}

// MARK: - Wrapping token layout

struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 1
    var verticalSpacing: CGFloat = 9

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += rowHeight + verticalSpacing
                x = 0
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            maxX = max(maxX, x)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(width, maxX), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + verticalSpacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Pronunciation cache

enum QNPronunciation {
    private static let cache = NSCache<NSString, NSString>()

    static func title(_ article: Article) -> String {
        // 일본어가 아닌 글은 가나 변환을 하지 않는다. 일본어 토크나이저는 라틴
        // 문자에도 LatinTranscription을 주기 때문에, 영어 제목이 히라가나로
        // 바뀐 뒤 일본어 발음처럼 표시되는 버그가 있었다.
        guard article.language.usesFurigana else { return article.titleReading }
        let key = "ja|\(article.title)" as NSString
        if let hit = cache.object(forKey: key) { return hit as String }
        let tokens = FuriganaEngine.tokenize(article.title, language: article.language)
        let value = KanaHangul.transcribe(tokens: tokens)
        cache.setObject(value as NSString, forKey: key)
        return value
    }

    static func text(_ text: String) -> String {
        let key = text as NSString
        if let hit = cache.object(forKey: key) { return hit as String }
        let value = KanaHangul.transcribe(tokens: FuriganaEngine.tokenize(text))
        cache.setObject(value as NSString, forKey: key)
        return value
    }

    /// 문장 발음은 스크롤·hover 때마다 다시 계산하면 수십 ms 를 잡아먹는다.
    /// 같은 문장은 한 번만 변환하고 캐시한다.
    static func sentence(_ sentence: Sentence) -> String {
        let key = "\(sentence.reading)|\(sentence.tokens.count)|\(sentence.text)" as NSString
        if let hit = cache.object(forKey: key) { return hit as String }
        let value: String
        if sentence.tokens.isEmpty {
            value = KanaHangul.transcribe(sentence.reading)
        } else {
            value = KanaHangul.transcribe(tokens: sentence.tokens)
        }
        cache.setObject(value as NSString, forKey: key)
        return value
    }
}

// MARK: - Three-line title

extension Article {
    /// 3줄의 가운데 줄. 일본어는 한국어 발음, 영어는 핵심 단어 뜻.
    var middleLineText: String {
        language == .japanese ? QNPronunciation.title(self) : titleReading
    }

    func middleLineText(for sentence: Sentence) -> String {
        sentence.middleLineText(language: language)
    }
}

extension Sentence {
    /// 3줄의 가운데 줄. 일본어는 한국어 발음, 영어는 핵심 단어 뜻.
    func middleLineText(language: ContentLanguage) -> String {
        switch language {
        case .japanese:
            return QNPronunciation.sentence(self)
        case .english:
            return glossary.map { "\($0.term) \($0.meaning)" }.joined(separator: " · ")
        }
    }
}

struct ThreeLineTitle: View {
    var japanese: String
    var pronunciation: String
    var meaning: String
    var jpSize: CGFloat = 30
    var pronSize: CGFloat = 13.5
    var meaningSize: CGFloat = 13.5
    var spacing: CGFloat = 5
    var showFurigana: Bool = true
    var meaningPending: Bool = false
    /// 번역이 진행 중일 때 ‘뜻 준비 중’ 대신 보여 줄 문구.
    var meaningPendingLabel: String = L("뜻 준비 중")
    var showPronunciation: Bool = true
    var showMeaning: Bool = true
    var maxTitleLines: Int? = nil
    /// 발음·뜻 줄 수 상한. 플로팅 카드처럼 높이가 고정된 곳에서 넘침을 막는다.
    var maxPronunciationLines: Int? = nil
    var maxMeaningLines: Int? = nil
    /// 제목을 읽는 중일 때 현재 단어의 `japanese` 기준 UTF-16 범위.
    var spokenRange: NSRange? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            RubyText(
                text: japanese,
                size: jpSize,
                weight: .semibold,
                showRuby: showFurigana,
                maxLines: maxTitleLines,
                highlightRange: spokenRange
            )
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(japanese)
            if showPronunciation {
                Text(pronunciation)
                    .font(QNFont.pron(pronSize))
                    .foregroundStyle(QNColor.jade)
                    .lineLimit(maxPronunciationLines)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityLabel(L("발음 %@", pronunciation))
            }
            if showMeaning {
                Text(meaningPending ? meaningPendingLabel : meaning)
                    .font(QNFont.meaning(meaningSize))
                    .foregroundStyle(meaningPending ? QNColor.faint : QNColor.textSoft)
                    .lineLimit(maxMeaningLines)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
    }
}

// MARK: - Word token chip

struct TokenChip: View {
    var token: Token
    var size: CGFloat = 20
    var showFurigana: Bool = true
    var highlightNew: Bool = false
    var highlightSpoken: Bool = false
    var onTap: (() -> Void)?
    @State private var hovering = false

    /// 토큰 후리가나 분석은 렌더마다 CFStringTokenizer 를 새로 만든다.
    /// 같은 표기는 한 번만 계산하고 캐시한다.
    private final class RunBox {
        let text: String
        let ruby: String?

        init(text: String, ruby: String?) {
            self.text = text
            self.ruby = ruby
        }
    }

    private static let runCache = NSCache<NSString, RunBox>()

    private var run: (text: String, ruby: String?) {
        let key = "\(showFurigana ? 1 : 0)|\(token.surface)|\(token.reading)" as NSString
        if let hit = Self.runCache.object(forKey: key) {
            return (hit.text, hit.ruby)
        }
        let value = computeRun()
        Self.runCache.setObject(RunBox(text: value.text, ruby: value.ruby), forKey: key)
        return value
    }

    private func computeRun() -> (text: String, ruby: String?) {
        let runs = showFurigana ? FuriganaEngine.rubyRuns(for: token.surface) : []
        if let first = runs.first, runs.count == 1, let ruby = first.ruby, !ruby.isEmpty {
            return (token.surface, ruby)
        }
        // A token may contain multiple kanji runs; show the token reading above it.
        let surface = token.surface
        let reading = token.reading
        let hasKanji = surface.unicodeScalars.contains { scalar in
            (0x4E00...0x9FFF).contains(scalar.value)
        }
        if showFurigana, hasKanji, reading != surface, !reading.isEmpty {
            return (surface, reading)
        }
        return (surface, nil)
    }

    private var isPunctuation: Bool {
        token.surface.count == 1 && token.surface.rangeOfCharacter(from: .punctuationCharacters) != nil
    }

    /// 읽는 중인 단어는 은은한 금색 배경으로 표시한다.
    private var spokenFill: Color {
        highlightSpoken ? QNColor.gold.opacity(0.20) : Color.clear
    }

    var body: some View {
        if isPunctuation {
            Text(token.surface)
                .font(QNFont.jp(size))
                .foregroundStyle(QNColor.text.opacity(0.8))
                .padding(.top, showFurigana ? 15 : 0)
                .padding(.horizontal, 0.5)
                .background {
                    // 배경만 넓혀 하이라이트가 켜질 때 글자가 밀리지 않게 한다.
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(spokenFill)
                        .padding(.horizontal, -2.5)
                }
        } else {
            Button(action: { onTap?() }) {
                VStack(spacing: 1) {
                    Text(run.ruby ?? " ")
                        .font(.system(size: max(8, size * 0.48), weight: .regular))
                        .foregroundStyle(QNColor.muted)
                        .lineLimit(1)
                        .frame(height: max(10, size * 0.55))
                        .opacity(run.ruby == nil ? 0 : 1)
                    Text(token.surface)
                        .font(QNFont.jp(size))
                        .foregroundStyle(QNColor.text)
                }
                .padding(.horizontal, 1.5)
                .padding(.vertical, 1)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(highlightSpoken ? spokenFill : (hovering ? QNColor.surface2 : Color.clear))
                )
                .overlay(alignment: .bottom) {
                    if highlightSpoken {
                        Rectangle()
                            .fill(QNColor.gold.opacity(0.85))
                            .frame(height: 2)
                            .offset(y: 2)
                    } else if highlightNew {
                        Rectangle()
                            .fill(QNColor.gold.opacity(0.55))
                            .frame(height: 2)
                            .offset(y: 2)
                    }
                }
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(token.reading == token.surface ? token.surface : "\(token.surface) · \(token.reading)")
            .accessibilityLabel("\(token.surface), \(token.reading)")
        }
    }
}
