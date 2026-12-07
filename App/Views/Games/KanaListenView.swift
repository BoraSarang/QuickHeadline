import SwiftUI
import QuickHeadlineCore

/// The app reads a kana twice; the player picks the character. Wrong choices
/// quietly step aside instead of costing anything, so the round stays a listen
/// and a guess rather than a test.
struct KanaListenView: View {
    let pairs: [KanaPair]
    let speak: (String) -> Void
    /// How many kana this board asks for. One for a free-play round; three for a
    /// curated listening board.
    let rounds: Int
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var puzzle: KanaListenPuzzle?
    @State private var session: KanaListenSession?
    @State private var solvedTargets: Set<String> = []
    @State private var solvedCount = 0
    @State private var wrongChoice: String?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        pairs: [KanaPair],
        speak: @escaping (String) -> Void,
        rounds: Int = 1,
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.pairs = pairs
        self.speak = speak
        self.rounds = max(1, rounds)
        self.onClose = onClose
        self.onFinish = onFinish
        let made = KanaListenGenerator.make(pairs: pairs)
        _puzzle = State(initialValue: made)
        _session = State(initialValue: made.map(KanaListenSession.init))
    }

    var body: some View {
        if let puzzle, let session {
            content(puzzle: puzzle, session: session)
                .task(id: puzzle.id) {
                    guard !session.isComplete else { return }
                    try? await Task.sleep(for: .milliseconds(320))
                    guard !Task.isCancelled else { return }
                    speak(puzzle.spokenText)
                }
        } else {
            emptyState
        }
    }

    private func content(
        puzzle: KanaListenPuzzle,
        session: KanaListenSession
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            listenCard(puzzle: puzzle, session: session)

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 10),
                    count: 3
                ),
                spacing: 10
            ) {
                ForEach(puzzle.choices, id: \.self) { choice in
                    choiceTile(choice, session: session)
                }
            }

            if session.isComplete {
                completionCard(puzzle)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: - Listening card

    private func listenCard(
        puzzle: KanaListenPuzzle,
        session: KanaListenSession
    ) -> some View {
        QNGameCard(padding: 18) {
            HStack(spacing: 18) {
                speakerButton

                VStack(alignment: .leading, spacing: 4) {
                    Text(session.isComplete
                        ? L("정답은 ‘%@’였어요", puzzle.target)
                        : L("무슨 글자였나요?"))
                        .font(.system(size: 21, weight: .bold, design: .serif))
                        .foregroundStyle(QNGameColor.ink)
                    Text(session.isComplete
                        ? L("‘%@’는 ‘%@’라고 읽어요.", puzzle.target, puzzle.reading)
                        : L("읽어 주는 글자를 듣고 아래에서 골라 보세요."))
                        .font(QNFont.caption(11.5))
                        .foregroundStyle(QNGameColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    if let source = puzzle.sourceTitle, !source.isEmpty {
                        Text(L("「%@」에서 만난 글자", source))
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNGameColor.inkFaint)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if rounds > 1 {
                    Text(L("%d / %d", min(solvedCount + 1, rounds), rounds))
                        .font(QNFont.caption(10).weight(.medium))
                        .foregroundStyle(QNGameColor.inkSoft)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(QNGameColor.paperShade))
                }

                if !session.isComplete {
                    Text(L("남은 %d개", session.remainingChoices.count))
                        .font(QNFont.caption(10).weight(.medium))
                        .foregroundStyle(QNGameColor.inkSoft)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(QNGameColor.paperShade))
                }
            }
        }
    }

    private var speakerButton: some View {
        Button {
            replay()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(QNGameColor.vermilion)
                    .frame(width: 64, height: 64)
                    .background(
                        Circle().fill(QNGameColor.paperShade)
                    )
                    .overlay(
                        Circle().strokeBorder(QNGameColor.vermilion.opacity(0.35), lineWidth: 1.2)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(QNGameColor.vermilion.opacity(0.16), lineWidth: 5)
                            .padding(-5)
                    )
                Text(L("다시 듣기"))
                    .font(QNFont.caption(9.5).weight(.medium))
                    .foregroundStyle(QNGameColor.inkMuted)
            }
        }
        .buttonStyle(.plain)
        .help(L("다시 듣기"))
        .accessibilityLabel(L("다시 듣기"))
    }

    // MARK: - Choices

    private func choiceTile(_ choice: String, session: KanaListenSession) -> some View {
        let solved = session.isComplete && choice == session.puzzle.target
        let rejected = session.wrong.contains(choice)
        let wrong = wrongChoice == choice
        let reading = solved ? session.puzzle.reading : ""

        return Button {
            choose(choice)
        } label: {
            VStack(spacing: 2) {
                Text(choice)
                    .font(.system(size: 38, weight: .medium))
                    .foregroundStyle(
                        rejected
                            ? QNGameColor.inkFaint
                            : (solved ? QNGameColor.ink : QNGameColor.ink)
                    )
                Text(reading.isEmpty ? " " : reading)
                    .font(QNFont.caption(10))
                    .foregroundStyle(solved ? QNGameColor.jade : QNGameColor.inkMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 86)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        solved
                            ? QNGameColor.gold.opacity(0.20)
                            : QNGameColor.card
                    )
            )
            .overlay(alignment: .topTrailing) {
                if solved {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(QNGameColor.paper)
                        .frame(width: 17, height: 17)
                        .background(Circle().fill(QNGameColor.gold))
                        .padding(6)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(
                        solved
                            ? QNGameColor.gold.opacity(0.75)
                            : (wrong ? QNGameColor.vermilion.opacity(0.8) : QNGameColor.paperLine),
                        style: StrokeStyle(
                            lineWidth: solved ? 1.4 : 1,
                            dash: wrong ? [4, 3] : []
                        )
                    )
            )
            .opacity(rejected ? 0.45 : 1)
            .offset(x: wrong ? shake : 0)
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(rejected || session.isComplete)
        .accessibilityLabel(choice)
        .accessibilityValue(solved ? session.puzzle.reading : "")
    }

    // MARK: - Completion

    private func completionCard(_ puzzle: KanaListenPuzzle) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("‘%@’는 ‘%@’라고 읽어요", puzzle.target, puzzle.reading))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("소리와 글자가 이어졌어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                HStack(spacing: 8) {
                    // Free play is one puzzle per round; keep the next-puzzle
                    // button available so practice can continue without leaving
                    // the board. Curated rounds still stop at the last puzzle.
                    if rounds == 1 || solvedCount < rounds {
                        Button(L("다음 글자")) { nextPuzzle() }
                            .buttonStyle(QNGamePrimaryButtonStyle())
                    }
                    Button(L("한 번 더")) { replayPuzzle() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Button(L("한 판으로")) { onClose() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "speaker.wave.2")
                .font(.system(size: 22))
                .foregroundStyle(QNGameColor.inkFaint)
            Text(L("가나를 6자 이상 만나면 소리 놀이가 열려요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private func replay() {
        guard let puzzle else { return }
        speak(puzzle.spokenText)
    }

    private func choose(_ choice: String) {
        guard var updated = session else { return }
        let outcome = updated.tap(choice)
        withAnimation(.easeOut(duration: 0.14)) {
            session = updated
        }

        guard case .wrong = outcome else {
            wrongChoice = nil
            if case .correct = outcome, let target = puzzle?.target {
                solvedTargets.insert(target)
                solvedCount = solvedTargets.count
                if solvedCount >= rounds { onFinish() }
            }
            return
        }

        wrongChoice = choice
        if !reduceMotion {
            withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
                shake = 4
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(.easeOut(duration: 0.12)) {
                wrongChoice = nil
                shake = 0
            }
        }
    }

    private func nextPuzzle() {
        guard let made = KanaListenGenerator.make(pairs: pairs) else { return }
        // A free-play round is exactly one puzzle: clear the tally so the next
        // solve counts as a fresh round (and records a finish) even when the
        // generator happens to pick a kana that was already solved.
        if rounds == 1 {
            solvedTargets.removeAll()
            solvedCount = 0
        }
        withAnimation(.easeOut(duration: 0.18)) {
            puzzle = made
            session = KanaListenSession(puzzle: made)
            wrongChoice = nil
            shake = 0
        }
    }

    private func replayPuzzle() {
        guard let puzzle else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            session = KanaListenSession(puzzle: puzzle)
            wrongChoice = nil
            shake = 0
        }
        speak(puzzle.spokenText)
    }
}
