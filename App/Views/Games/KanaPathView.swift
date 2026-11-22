import SwiftUI
import QuickHeadlineCore

/// Connect a start kana to a goal kana through neighbours that share a vowel
/// or a consonant. No quiz, no timer — the board itself is the rule.
struct KanaPathView: View {
    let kana: [String]
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var puzzle: KanaPathPuzzle?
    @State private var session: KanaPathSession?
    @State private var wrongIndex: Int?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(kana: [String], onClose: @escaping () -> Void, onFinish: @escaping () -> Void = {}) {
        self.kana = kana
        self.onClose = onClose
        self.onFinish = onFinish
        let made = KanaPathGenerator.make(kana: kana)
        _puzzle = State(initialValue: made)
        _session = State(initialValue: made.map(KanaPathSession.init))
    }

    var body: some View {
        if let puzzle, let session {
            content(puzzle: puzzle, session: session)
        } else {
            emptyState
        }
    }

    private func content(puzzle: KanaPathPuzzle, session: KanaPathSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            statusLine(session)

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 8),
                    count: puzzle.columns
                ),
                spacing: 8
            ) {
                ForEach(puzzle.tiles) { tile in
                    tileButton(tile, puzzle: puzzle, session: session)
                }
            }

            if !session.path.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("내 길"))
                        .font(QNFont.caption(10.5).weight(.medium))
                        .foregroundStyle(QNGameColor.inkMuted)
                    Text(session.pathText)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(QNGameColor.gold)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
            }

            if session.isComplete {
                completionCard(session)
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func statusLine(_ session: KanaPathSession) -> some View {
        HStack(spacing: 8) {
            Text(L("起에서 시작해 모음이나 자음이 같은 이웃 글자로 結까지 이어 보세요."))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)
            Spacer(minLength: 8)
            if !session.path.isEmpty {
                Text(L("%d자 이음", session.path.count))
                    .font(QNFont.caption(10).weight(.medium))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(QNGameColor.paperShade))
            }
        }
    }

    private func tileButton(
        _ tile: KanaPathTile,
        puzzle: KanaPathPuzzle,
        session: KanaPathSession
    ) -> some View {
        let selected = session.path.contains(tile.id)
        let current = session.path.last == tile.id
        let validNext = session.validNextIndices.contains(tile.id)
        let wrong = wrongIndex == tile.id
        let isStart = tile.id == puzzle.startIndex
        let isGoal = tile.id == puzzle.goalIndex
        let reading = MiniDictionary.kanaLabel(tile.character)

        return Button {
            tap(tile.id)
        } label: {
            VStack(spacing: 3) {
                Text(tile.character)
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(selected ? QNGameColor.ink : QNGameColor.ink)
                Text(reading)
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(selected ? QNGameColor.inkSoft : QNGameColor.inkMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 78)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        selected
                            ? QNGameColor.gold.opacity(current ? 0.24 : 0.15)
                            : QNGameColor.card
                    )
            )
            .overlay(alignment: .topLeading) {
                if isStart || isGoal {
                    Text(isStart ? "起" : "結")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(QNGameColor.paper)
                        .frame(width: 17, height: 17)
                        .background(
                            Circle().fill(isStart ? QNGameColor.vermilion : QNGameColor.jade)
                        )
                        .padding(5)
                }
            }
            .overlay(alignment: .topTrailing) {
                if validNext, !selected {
                    Circle()
                        .fill(QNGameColor.gold)
                        .frame(width: 5, height: 5)
                        .padding(8)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        borderColor(
                            selected: selected,
                            validNext: validNext,
                            wrong: wrong
                        ),
                        style: StrokeStyle(
                            lineWidth: selected ? 1.4 : 1,
                            dash: wrong || (validNext && !selected) ? [4, 3] : []
                        )
                    )
            )
            .shadow(color: .black.opacity(selected ? 0.10 : 0.05), radius: 2, y: 1)
            .offset(x: wrong ? shake : 0)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(L("%@ · %@", tile.character, reading))
        .accessibilityLabel(L("%@, %@", tile.character, reading))
        .accessibilityValue(
            selected ? L("내 길") : (validNext ? L("이어갈 수 있어요") : "")
        )
    }

    private func borderColor(selected: Bool, validNext: Bool, wrong: Bool) -> Color {
        if wrong { return QNGameColor.vermilion.opacity(0.85) }
        if selected { return QNGameColor.gold.opacity(0.9) }
        if validNext { return QNGameColor.gold.opacity(0.45) }
        return QNGameColor.paperLine
    }

    private func completionCard(_ session: KanaPathSession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("%d개의 글자로 길을 이었어요", session.path.count))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("같은 소리끼리 이어졌어요"))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                Text(session.pathText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(QNGameColor.gold)
                    .lineLimit(2)
                HStack(spacing: 8) {
                    Button(L("새 길")) { newPath() }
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
            Image(systemName: "square.grid.3x3")
                .font(.system(size: 22))
                .foregroundStyle(QNGameColor.inkFaint)
            Text(L("글자를 8자 이상 만나면 길이 열려요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private func tap(_ index: Int) {
        guard var updated = session else { return }
        let outcome = updated.tap(index)
        withAnimation(.easeOut(duration: 0.12)) {
            session = updated
        }

        switch outcome {
        case .notStart, .notAdjacent, .noLink:
            wrongIndex = index
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
                    shake = 4
                }
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(420))
                withAnimation(.easeOut(duration: 0.12)) {
                    wrongIndex = nil
                    shake = 0
                }
            }
        case .started, .stepped, .completed, .undone:
            wrongIndex = nil
        case .ignored:
            break
        }
    }

    private func newPath() {
        guard let made = KanaPathGenerator.make(kana: kana) else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            puzzle = made
            session = KanaPathSession(puzzle: made)
            wrongIndex = nil
            shake = 0
        }
    }
}
