import SwiftUI
import QuickHeadlineCore

/// Six pairs face down on the washi board. There is no timer and no penalty:
/// a wrong pair simply turns back after a moment.
struct MemoryView: View {
    let pairs: [MemoryPair]
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var session: MemorySession?
    @State private var missed: Set<Int> = []
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        pairs: [MemoryPair],
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.pairs = pairs
        self.onClose = onClose
        self.onFinish = onFinish
        _session = State(initialValue: MemoryGenerator.make(pairs: pairs))
    }

    var body: some View {
        if let session {
            content(session)
        } else {
            emptyState
        }
    }

    private func content(_ session: MemorySession) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            statusLine(session)

            if session.isComplete {
                completionCard(session)
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84, maximum: 118), spacing: 9)],
                spacing: 9
            ) {
                ForEach(session.cards.indices, id: \.self) { index in
                    cardButton(index: index, card: session.cards[index], session: session)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: session.matched)
        }
    }

    private func statusLine(_ session: MemorySession) -> some View {
        HStack(spacing: 8) {
            Text(L("짝을 찾아 두 장씩 뒤집어요."))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)
            Spacer()
            if !session.isComplete {
                Text(L("%d쌍 남음", session.pairCount - session.matchedCount))
                    .font(QNFont.caption(10).weight(.medium))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(QNGameColor.paperShade))
            }
        }
    }

    private func cardButton(index: Int, card: MemoryCard, session: MemorySession) -> some View {
        let matched = session.isMatched(card)
        let faceUp = session.isFaceUp(index) || matched
        let wrong = missed.contains(index)

        return Button {
            tap(index)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(faceUp ? QNGameColor.card : QNGameColor.paperShade)

                if faceUp {
                    VStack(spacing: 3) {
                        Text(card.text)
                            .font(
                                card.isAnswer
                                    ? .system(size: 14, weight: .semibold)
                                    : .system(size: 27, weight: .medium, design: .serif)
                            )
                            .foregroundStyle(card.isAnswer ? QNGameColor.jade : QNGameColor.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                        if let hint = card.hint, !hint.isEmpty, !card.isAnswer {
                            Text(hint)
                                .font(.system(size: 9))
                                .foregroundStyle(QNGameColor.inkFaint)
                                .lineLimit(1)
                        }
                    }
                    .padding(6)
                } else {
                    Text("記憶")
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .tracking(2)
                        .foregroundStyle(QNGameColor.paperLine)
                }
            }
            .frame(height: 86)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        borderColor(faceUp: faceUp, matched: matched, wrong: wrong),
                        style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                    )
            )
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
            .shadow(color: .black.opacity(faceUp ? 0.10 : 0.06), radius: 2, y: 1)
            .scaleEffect(matched ? 1.01 : 1)
            .offset(x: wrong ? shake : 0)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(matched)
        .accessibilityLabel(faceUp ? card.text : L("뒤집힌 카드"))
        .accessibilityValue(matched ? L("맞춤") : "")
    }

    private func borderColor(faceUp: Bool, matched: Bool, wrong: Bool) -> Color {
        if matched { return QNGameColor.gold.opacity(0.55) }
        if wrong { return QNGameColor.vermilion.opacity(0.85) }
        if faceUp { return QNGameColor.vermilion.opacity(0.45) }
        return QNGameColor.paperLine
    }

    private func tap(_ index: Int) {
        guard var updated = session else { return }
        let outcome = updated.flip(index)
        withAnimation(.easeOut(duration: 0.15)) {
            session = updated
        }
        guard case .miss = outcome else { return }

        missed = Set(updated.faceUp)
        if reduceMotion {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(620))
                withAnimation(.easeOut(duration: 0.15)) {
                    session?.hideMismatch()
                    missed = []
                }
            }
            return
        }
        withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
            shake = 4
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(620))
            withAnimation(.easeOut(duration: 0.15)) {
                session?.hideMismatch()
                missed = []
                shake = 0
            }
        }
    }

    private func replay() {
        withAnimation(.easeOut(duration: 0.18)) {
            session = MemoryGenerator.make(pairs: pairs)
            missed = []
            shake = 0
        }
    }

    private func completionCard(_ session: MemorySession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("%d쌍을 다 맞췄어요", session.pairCount))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("기억으로 다시 만난 것들"))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "記憶", size: 46)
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

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(L("뒤집을 짝이 부족해요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.inkSoft)
            Text(L("글을 조금 더 읽으면 여기에 짝이 생겨요."))
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNGameColor.inkFaint)
            Button(L("한 판으로")) { onClose() }
                .buttonStyle(QNGameSecondaryButtonStyle())
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }
}
