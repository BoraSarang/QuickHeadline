import SwiftUI
import QuickHeadlineCore

/// A 5×5 listening card. The app reads a kana twice; the player finds it on the
/// board. One line is the round's goal, and the other cells are quiet decoys.
struct KanaBingoView: View {
    let kana: [String]
    let speak: (String) -> Void
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var puzzle: KanaBingoPuzzle?
    @State private var session: KanaBingoSession?
    @State private var wrongIndex: Int?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        kana: [String],
        speak: @escaping (String) -> Void,
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.kana = kana
        self.speak = speak
        self.onClose = onClose
        self.onFinish = onFinish
        let made = KanaBingoGenerator.make(kana: kana)
        _puzzle = State(initialValue: made)
        _session = State(initialValue: made.map(KanaBingoSession.init))
    }

    var body: some View {
        if let puzzle, let session {
            content(puzzle: puzzle, session: session)
                .task {
                    try? await Task.sleep(for: .milliseconds(380))
                    guard !Task.isCancelled, let text = session.spokenText else { return }
                    speak(text)
                }
        } else {
            emptyState
        }
    }

    private func content(puzzle: KanaBingoPuzzle, session: KanaBingoSession) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            statusLine(session)

            if session.isComplete {
                completionCard(session)
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 5),
                spacing: 7
            ) {
                ForEach(puzzle.cells.indices, id: \.self) { index in
                    cell(index: index, puzzle: puzzle, session: session)
                }
            }
            .frame(maxWidth: 430)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: session.marked)

            Text(L("들은 글자를 한 줄로 채우면 한 판이 끝나요."))
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNGameColor.inkFaint)
        }
    }

    private func statusLine(_ session: KanaBingoSession) -> some View {
        HStack(spacing: 10) {
            Button {
                replaySound(session)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .medium))
                    Text(L("다시 듣기"))
                        .font(QNFont.caption(11).weight(.medium))
                }
                .foregroundStyle(QNGameColor.vermilion)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(QNGameColor.paperShade))
                .overlay(
                    Capsule().strokeBorder(QNGameColor.vermilion.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .help(L("다시 듣기"))
            .accessibilityLabel(L("다시 듣기"))

            Text(L("듣고 찾기"))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)

            Spacer()

            Text(L("%d / %d", session.completedCount, session.puzzle.callOrder.count))
                .font(QNFont.caption(10).weight(.medium).monospacedDigit())
                .foregroundStyle(QNGameColor.inkSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(QNGameColor.paperShade))
        }
    }

    private func cell(
        index: Int,
        puzzle: KanaBingoPuzzle,
        session: KanaBingoSession
    ) -> some View {
        let marked = session.marked.contains(index)
        let wrong = wrongIndex == index
        let inLine = session.isComplete && puzzle.line.contains(index)

        return Button {
            tap(index)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(marked ? QNGameColor.gold.opacity(inLine ? 0.22 : 0.14) : QNGameColor.card)

                Text(puzzle.cells[index])
                    .font(.system(size: 24, weight: .medium, design: .serif))
                    .foregroundStyle(marked ? QNGameColor.inkMuted : QNGameColor.ink)
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(
                        borderColor(marked: marked, wrong: wrong),
                        style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                    )
            )
            .overlay(alignment: .topTrailing) {
                if marked {
                    Image(systemName: "checkmark")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(QNGameColor.paper)
                        .frame(width: 15, height: 15)
                        .background(Circle().fill(QNGameColor.gold))
                        .padding(4)
                }
            }
            .offset(x: wrong ? shake : 0)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(marked)
        .accessibilityLabel(puzzle.cells[index])
        .accessibilityValue(marked ? L("찾음") : "")
    }

    private func borderColor(marked: Bool, wrong: Bool) -> Color {
        if marked { return QNGameColor.gold.opacity(0.55) }
        if wrong { return QNGameColor.vermilion.opacity(0.85) }
        return QNGameColor.paperLine
    }

    private func tap(_ index: Int) {
        guard var updated = session else { return }
        let outcome = updated.tap(index)
        withAnimation(.easeOut(duration: 0.14)) {
            session = updated
        }

        switch outcome {
        case .marked:
            wrongIndex = nil
            let next = updated.spokenText
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(320))
                if let next { speak(next) }
            }
        case .completed:
            wrongIndex = nil
        case .wrong:
            wrongIndex = index
            if reduceMotion {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(360))
                    wrongIndex = nil
                }
                return
            }
            withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
                shake = 4
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                withAnimation(.easeOut(duration: 0.12)) {
                    wrongIndex = nil
                    shake = 0
                }
            }
        case .ignored:
            break
        }
    }

    private func replaySound(_ session: KanaBingoSession) {
        if let text = session.spokenText {
            speak(text)
        }
    }

    private func replay() {
        guard let made = KanaBingoGenerator.make(kana: kana) else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            puzzle = made
            session = KanaBingoSession(puzzle: made)
            wrongIndex = nil
            shake = 0
        }
        if let first = made.callOrder.first {
            let target = made.cells[first]
            speak("\(target)。\(target)。")
        }
    }

    private func completionCard(_ session: KanaBingoSession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("한 줄을 채웠어요"))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("들은 글자를 모두 찾았어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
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
            Text(L("들을 글자가 부족해요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.inkSoft)
            Text(L("가나를 25자 이상 만나면 열려요."))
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
