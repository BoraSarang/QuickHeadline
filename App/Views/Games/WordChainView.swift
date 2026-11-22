import SwiftUI
import QuickHeadlineCore

/// Shiritori with the words the reader tapped. The last sound of one word
/// decides which words can follow; the chain ends naturally when nothing fits.
struct WordChainView: View {
    let words: [WordPair]
    let language: ContentLanguage
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var session: WordChainSession?
    @State private var wrongID: String?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        words: [WordPair],
        language: ContentLanguage,
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.words = words
        self.language = language
        self.onClose = onClose
        self.onFinish = onFinish
        _session = State(initialValue: words.isEmpty ? nil : WordChainSession(words: words, limit: 8))
    }

    var body: some View {
        if let session {
            content(session)
        } else {
            emptyState
        }
    }

    private func content(_ session: WordChainSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            statusLine(session)
            chainCard(session)

            if session.isComplete {
                completionCard(session)
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                requiredLine(session)
                poolArea(session)
            }
        }
    }

    private func statusLine(_ session: WordChainSession) -> some View {
        HStack(spacing: 8) {
            Text(L("끝 글자로 시작하는 단어를 이어 보세요."))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)
            Spacer(minLength: 8)
            Text(L("%d개 이음", session.chain.count))
                .font(QNFont.caption(10).weight(.medium))
                .foregroundStyle(QNGameColor.inkSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(QNGameColor.paperShade))
        }
    }

    private func chainCard(_ session: WordChainSession) -> some View {
        QNGameCard(padding: 14) {
            FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(Array(session.chain.enumerated()), id: \.element.id) { offset, word in
                    if offset > 0 {
                        Text("→")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(QNGameColor.gold.opacity(0.8))
                    }
                    chainChip(word, isLast: offset == session.chain.count - 1)
                }
                if session.chain.isEmpty {
                    Text(L("단어를 고르면 사슬이 시작돼요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNGameColor.inkMuted)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        }
    }

    private func chainChip(_ word: WordPair, isLast: Bool) -> some View {
        VStack(spacing: 1) {
            Text(word.word)
                .font(language == .japanese
                    ? .system(size: 17, weight: .medium)
                    : .system(size: 14, weight: .semibold))
                .foregroundStyle(QNGameColor.ink)
            if language == .japanese, !word.reading.isEmpty {
                Text(word.reading)
                    .font(QNFont.pron(9.5))
                    .foregroundStyle(QNGameColor.jade)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isLast ? QNGameColor.gold.opacity(0.15) : QNGameColor.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    isLast ? QNGameColor.gold.opacity(0.65) : QNGameColor.paperLine,
                    lineWidth: 1
                )
        )
    }

    private func requiredLine(_ session: WordChainSession) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            if let unit = session.requiredUnit {
                Text(L("다음은 ‘%@’로 시작하는 단어예요.", unit))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNGameColor.inkMuted)
                Text(unit)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(QNGameColor.vermilion)
                if language == .japanese {
                    Text(MiniDictionary.kanaLabel(unit))
                        .font(QNFont.caption(10))
                        .foregroundStyle(QNGameColor.inkMuted)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func poolArea(_ session: WordChainSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("남은 단어"))
                .font(QNFont.caption(10.5).weight(.medium))
                .foregroundStyle(QNGameColor.inkMuted)

            FlowLayout(horizontalSpacing: 7, verticalSpacing: 7) {
                ForEach(session.remaining) { word in
                    poolButton(word)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func poolButton(_ word: WordPair) -> some View {
        let wrong = wrongID == word.id
        return Button {
            choose(word.id)
        } label: {
            VStack(spacing: 1) {
                Text(word.word)
                    .font(language == .japanese
                        ? .system(size: 18, weight: .medium)
                        : .system(size: 15, weight: .semibold))
                    .foregroundStyle(QNGameColor.ink)
                if language == .japanese, !word.reading.isEmpty {
                    Text(word.reading)
                        .font(QNFont.pron(9.5))
                        .foregroundStyle(QNGameColor.jade)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(wrong ? QNGameColor.vermilion.opacity(0.08) : QNGameColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        wrong ? QNGameColor.vermilion.opacity(0.75) : QNGameColor.paperLine,
                        style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                    )
            )
            .offset(x: wrong ? shake : 0)
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(word.meaning)
        .accessibilityLabel(word.word)
        .accessibilityHint(word.meaning)
    }

    private func completionCard(_ session: WordChainSession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("%d개의 단어로 이어졌어요", session.chain.count))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("이어지는 단어가 없어 여기서 끝났어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                Text(session.chainText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(QNGameColor.gold)
                    .lineLimit(3)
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
            Image(systemName: "link")
                .font(.system(size: 22))
                .foregroundStyle(QNGameColor.inkFaint)
            Text(L("글에서 만난 단어가 5개 이상이면 단어 사슬이 열려요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private func choose(_ wordID: String) {
        guard var updated = session else { return }
        let outcome = updated.choose(wordID)
        withAnimation(.easeOut(duration: 0.14)) {
            session = updated
        }
        guard case .wrong = outcome else {
            wrongID = nil
            return
        }
        wrongID = wordID
        if !reduceMotion {
            withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
                shake = 4
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(.easeOut(duration: 0.12)) {
                wrongID = nil
                shake = 0
            }
        }
    }

    private func replay() {
        withAnimation(.easeOut(duration: 0.18)) {
            session = WordChainSession(words: words, limit: 8)
            wrongID = nil
            shake = 0
        }
    }
}
