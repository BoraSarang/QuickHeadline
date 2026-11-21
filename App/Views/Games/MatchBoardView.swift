import SwiftUI
import QuickHeadlineCore

enum MatchBoardStyle {
    case kana
    case word(ContentLanguage)
}

/// Shared pair-matching board for kana ↔ reading and word ↔ meaning.
struct MatchBoardView: View {
    let pairs: [MatchPair]
    let limit: Int
    let style: MatchBoardStyle
    let onClose: () -> Void

    @State private var session: MatchSession
    @State private var wrongIDs: Set<String> = []
    @State private var hintCard: MatchCard?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(pairs: [MatchPair], limit: Int, style: MatchBoardStyle, onClose: @escaping () -> Void) {
        self.pairs = pairs
        self.limit = limit
        self.style = style
        self.onClose = onClose
        _session = State(initialValue: MatchSession(pairs: pairs, limit: limit))
    }

    private var remaining: Int {
        max(0, session.pairs.count - session.matchedPairIDs.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            statusLine

            if session.isComplete {
                completionCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 132, maximum: 190), spacing: 10)],
                spacing: 10
            ) {
                ForEach(session.cards) { card in
                    cardButton(card)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: session.matchedPairIDs)

            if let hintCard, let hint = hintCard.hint, !hint.isEmpty {
                Text(L("「%@」에서 만났어요", hint))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                    .transition(.opacity)
            }

            Text(L("점수도 타이머도 없어요. 다 맞히면 끝나요."))
                .font(QNFont.caption(10))
                .foregroundStyle(QNColor.faint)
        }
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            Text(instruction)
                .font(QNFont.caption(12))
                .foregroundStyle(QNColor.muted)
            Spacer()
            if !session.isComplete {
                Text(L("%d쌍 남음", remaining))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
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
                .frame(minHeight: 86)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                        .fill(background(matched: matched, selected: selected))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                        .strokeBorder(
                            borderColor(matched: matched, selected: selected, wrong: wrong),
                            style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                        )
                )
                .scaleEffect(matched ? 1.02 : 1)
                .offset(x: wrong ? shake : 0)
                .contentShape(RoundedRectangle(cornerRadius: QN.rMD, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(matched)
        .help(card.hint ?? "")
        .accessibilityLabel(card.text)
        .accessibilityHint(card.hint ?? "")
        .accessibilityValue(matched ? L("맞춤") : (selected ? L("선택함") : ""))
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
        QNCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("%d쌍을 다 맞췄어요", session.pairs.count))
                    .font(QNFont.title(18))
                    .foregroundStyle(QNColor.text)
                Text(L("이번 판에 만난 것들"))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.muted)
                FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    ForEach(session.pairs) { pair in
                        Text("\(pair.term) · \(pair.answer)")
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNColor.textSoft)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(QNColor.surface2)
                            )
                    }
                }
                HStack(spacing: 8) {
                    Button(L("한 번 더")) { replay() }
                        .buttonStyle(QNPrimaryButtonStyle())
                    Button(L("도감으로")) { onClose() }
                        .buttonStyle(QNSecondaryButtonStyle())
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
        if matched { return QNColor.text.opacity(0.75) }
        switch style {
        case .kana:
            return card.face == .term ? QNColor.text : QNColor.jade
        case .word:
            return card.face == .term ? QNColor.text : QNColor.textSoft
        }
    }

    private func background(matched: Bool, selected: Bool) -> Color {
        if matched { return QNColor.jadeSoft }
        if selected { return QNColor.accent.opacity(0.10) }
        return QNColor.surface
    }

    private func borderColor(matched: Bool, selected: Bool, wrong: Bool) -> Color {
        if matched { return QNColor.jade }
        if wrong { return QNColor.lineStrong }
        if selected { return QNColor.accent }
        return QNColor.line
    }
}
