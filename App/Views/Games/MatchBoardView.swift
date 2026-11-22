import SwiftUI
import QuickHeadlineCore

enum MatchBoardStyle {
    case kana
    case word(ContentLanguage)
}

/// Shared pair-matching board for kana ↔ reading and word ↔ meaning.
/// Cards are laid out like small paper fuda on the washi board.
struct MatchBoardView: View {
    let pairs: [MatchPair]
    let limit: Int
    let style: MatchBoardStyle
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var session: MatchSession
    @State private var wrongIDs: Set<String> = []
    @State private var hintCard: MatchCard?
    @State private var hoveredID: String?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        pairs: [MatchPair],
        limit: Int,
        style: MatchBoardStyle,
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.pairs = pairs
        self.limit = limit
        self.style = style
        self.onClose = onClose
        self.onFinish = onFinish
        _session = State(initialValue: MatchSession(pairs: pairs, limit: limit))
    }

    private var remaining: Int {
        max(0, session.pairs.count - session.matchedPairIDs.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            statusLine

            if session.isComplete {
                completionCard
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 170, maximum: 200), spacing: 11)],
                spacing: 11
            ) {
                ForEach(session.cards) { card in
                    cardButton(card)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: session.matchedPairIDs)

            if let hintCard, let hint = hintCard.hint, !hint.isEmpty {
                Text(L("「%@」에서 만났어요", hint))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNGameColor.inkMuted)
                    .transition(.opacity)
            }
        }
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            Text(instruction)
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)
            Spacer()
            if !session.isComplete {
                Text(L("%d쌍 남음", remaining))
                    .font(QNFont.caption(10).weight(.medium))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(QNGameColor.paperShade))
            }
        }
    }

    private var instruction: String {
        switch style {
        case .kana:
            return L("글자와 읽기를 맞춰 보세요.")
        case .word:
            return L("단어와 뜻을 맞춰 보세요.")
        }
    }

    private func cardButton(_ card: MatchCard) -> some View {
        let matched = session.isMatched(card)
        let selected = session.selectedCardID == card.id
        let wrong = wrongIDs.contains(card.id)
        let hovered = hoveredID == card.id && !matched

        return Button {
            tap(card)
        } label: {
            Text(card.text)
                .font(font(for: card))
                .foregroundStyle(foreground(for: card, matched: matched))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 100)
                .padding(.horizontal, 9)
                .padding(.top, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(background(matched: matched, selected: selected))
                )
                .overlay(alignment: .top) {
                    // 紙牌の色帯 — the face, not the answer, sets the colour.
                    Capsule(style: .continuous)
                        .fill(matched ? QNGameColor.gold : edgeColor(for: card))
                        .frame(height: 3)
                        .padding(.horizontal, 14)
                        .padding(.top, 7)
                        .opacity(matched ? 0.9 : 0.8)
                }
                .overlay(alignment: .topTrailing) {
                    if matched {
                        Image(systemName: "checkmark")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(QNGameColor.paper)
                            .frame(width: 15, height: 15)
                            .background(Circle().fill(QNGameColor.gold))
                            .padding(6)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            borderColor(matched: matched, selected: selected, wrong: wrong),
                            style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                        )
                )
                .shadow(
                    color: .black.opacity(hovered ? 0.18 : (matched ? 0 : 0.08)),
                    radius: hovered ? 7 : 2,
                    y: hovered ? 4 : 1
                )
                .scaleEffect(matched ? 1.012 : (hovered ? 1.014 : 1))
                .offset(x: wrong ? shake : 0)
                .offset(y: hovered ? -1.5 : 0)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(matched)
        .help(card.hint ?? "")
        .accessibilityLabel(card.text)
        .accessibilityHint(card.hint ?? "")
        .accessibilityValue(matched ? L("맞춤") : (selected ? L("선택함") : ""))
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.12)) {
                if inside {
                    hoveredID = card.id
                } else if hoveredID == card.id {
                    hoveredID = nil
                }
            }
        }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                withAnimation(.easeOut(duration: 0.12)) { hintCard = card }
            }
        )
    }

    private func tap(_ card: MatchCard) {
        guard wrongIDs.isEmpty else { return }
        withAnimation(.easeOut(duration: 0.12)) {
            hintCard = card
        }
        var outcome: MatchOutcome = .ignored
        withAnimation(.easeOut(duration: 0.14)) {
            outcome = session.choose(card.id)
        }
        guard case let .mismatch(firstID, secondID) = outcome else { return }
        wrongIDs = [firstID, secondID]
        if reduceMotion {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                wrongIDs = []
            }
            return
        }
        withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
            shake = 5
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(380))
            withAnimation(.easeOut(duration: 0.12)) {
                wrongIDs = []
                shake = 0
            }
        }
    }

    private func replay() {
        withAnimation(.easeOut(duration: 0.18)) {
            session = MatchSession(pairs: pairs, limit: limit)
            wrongIDs = []
            hintCard = nil
            shake = 0
        }
    }

    private var completionCard: some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("%d쌍을 다 맞췄어요", session.pairs.count))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("이번 판에 만난 것들"))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    ForEach(session.pairs) { pair in
                        Text("\(pair.term) · \(pair.answer)")
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNGameColor.inkSoft)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(QNGameColor.paperShade)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(QNGameColor.paperLine, lineWidth: 0.8)
                            )
                    }
                }
                HStack(spacing: 8) {
                    Button(L("한 번 더")) { replay() }
                        .buttonStyle(QNGamePrimaryButtonStyle())
                    Button(L("한 판으로")) { onClose() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
    }

    // MARK: - Card appearance

    private func font(for card: MatchCard) -> Font {
        switch style {
        case .kana:
            return card.face == .term
                ? .system(size: 30, weight: .medium)
                : .system(size: 17, weight: .semibold)
        case .word(let language):
            if card.face == .term {
                return language == .japanese
                    ? .system(size: 22, weight: .medium)
                    : .system(size: 19, weight: .semibold)
            }
            return .system(size: 13.5, weight: .regular)
        }
    }

    private func foreground(for card: MatchCard, matched: Bool) -> Color {
        if matched { return QNGameColor.inkMuted }
        switch style {
        case .kana:
            return card.face == .term ? QNGameColor.ink : QNGameColor.jade
        case .word:
            return card.face == .term ? QNGameColor.ink : QNGameColor.inkSoft
        }
    }

    private func edgeColor(for card: MatchCard) -> Color {
        card.face == .term ? QNGameColor.vermilion : QNGameColor.jade
    }

    private func background(matched: Bool, selected: Bool) -> Color {
        if matched { return QNGameColor.gold.opacity(0.13) }
        if selected { return QNGameColor.vermilion.opacity(0.07) }
        return QNGameColor.card
    }

    private func borderColor(matched: Bool, selected: Bool, wrong: Bool) -> Color {
        if matched { return QNGameColor.gold.opacity(0.55) }
        if wrong { return QNGameColor.vermilion.opacity(0.8) }
        if selected { return QNGameColor.vermilion }
        return QNGameColor.paperLine
    }
}
