import SwiftUI
import QuickHeadlineCore

/// The separate game window. It keeps the app's paper-and-ink voice but puts
/// the round on a night table: washi board, seigaiha waves, a vermilion seal.
struct GameWindowView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismissWindow) private var dismissWindow
    @AppStorage("games.lastPlayed") private var lastPlayedGameRaw = ""

    var body: some View {
        ZStack {
            night
            if let game = model.activeGame {
                VStack(spacing: 0) {
                    header(game)
                    if game.curated == nil, game.content.availableModes.count > 1 {
                        modeStrip(game)
                            .frame(maxWidth: 860)
                            .padding(.horizontal, 40)
                            .padding(.bottom, 12)
                    }
                    GameBoardPanel {
                        GameContainerView(
                            game: game,
                            speak: speakKana,
                            onClose: { close() },
                            onFinish: { finish(game) }
                        )
                    }
                    .frame(maxWidth: 860, maxHeight: .infinity)
                    .padding(.horizontal, 40)
                    .padding(.bottom, 36)
                }
            } else {
                emptyState
            }
        }
        .ignoresSafeArea()
        .frame(minWidth: 880, minHeight: 620)
        .background(QNGameColor.night)
        .preferredColorScheme(.dark)
        .onDisappear {
            if let mode = model.activeGame?.mode, usesSpeech(mode) {
                model.speech.stop()
            }
        }
    }

    // MARK: - Night table

    private var night: some View {
        ZStack {
            LinearGradient(
                colors: [QNGameColor.nightSoft, QNGameColor.night],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [QNGameColor.vermilion.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 520
            )
            RadialGradient(
                colors: [QNGameColor.gold.opacity(0.10), .clear],
                center: .bottomTrailing,
                startRadius: 30,
                endRadius: 640
            )
            ShippoPattern(color: QNGameColor.mist.opacity(0.05), radius: 38)
            Fireflies()
            VStack(spacing: 0) {
                Spacer()
                SeigaihaBand(color: QNGameColor.gold.opacity(0.20), radius: 26, lineWidth: 0.9)
                    .frame(height: 150)
                    .mask(
                        LinearGradient(
                            colors: [.clear, .black],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Header

    private func header(_ game: CollectionGame) -> some View {
        HStack(alignment: .center, spacing: 16) {
            HankoStamp(text: "遊", size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow(for: game))
                    .font(QNFont.caption(9).weight(.semibold))
                    .tracking(3)
                    .foregroundStyle(QNGameColor.gold)
                Text(game.curated?.title ?? game.mode.playTitle)
                    .font(.system(size: 31, weight: .bold, design: .serif))
                    .foregroundStyle(QNGameColor.paper)
                Text(game.curated?.subtitle ?? game.mode.playBlurb)
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNGameColor.mist)
            }
            Spacer(minLength: 18)
            Button {
                close()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                    Text(L("그만두기"))
                        .font(QNFont.caption(11.5).weight(.medium))
                }
                .foregroundStyle(QNGameColor.mist)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.06)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(L("그만두기"))
        }
        .padding(.leading, 92)
        .padding(.trailing, 28)
        .padding(.top, 24)
        .padding(.bottom, 18)
    }

    private func modeStrip(_ game: CollectionGame) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(game.content.availableModes) { mode in
                    let selected = mode == game.mode
                    Button {
                        switchMode(mode, in: game)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.playSymbol)
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(mode.playTitle)
                                .font(QNFont.caption(11).weight(.medium))
                        }
                        .foregroundStyle(selected ? QNGameColor.night : QNGameColor.mist)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(selected ? QNGameColor.gold : Color.white.opacity(0.05))
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                selected ? Color.clear : Color.white.opacity(0.14),
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 18) {
            HankoStamp(text: "遊", size: 64)
            Text(L("아직 고른 놀이가 없어요"))
                .font(.system(size: 25, weight: .bold, design: .serif))
                .foregroundStyle(QNGameColor.paper)
            Text(L("한 판에서 놀이를 골라 주세요."))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.mist)
            Button(L("한 판으로")) { close() }
                .buttonStyle(QNGamePrimaryButtonStyle())
                .padding(.top, 4)
        }
    }

    // MARK: - Actions

    private func switchMode(_ mode: GameMode, in game: CollectionGame) {
        guard mode != game.mode else { return }
        if usesSpeech(game.mode) {
            model.speech.stop()
        }
        lastPlayedGameRaw = mode.rawValue
        model.activeGame = CollectionGame(mode: mode, content: game.content)
    }

    /// The listening game reads one kana at a time. Apple's local voice starts
    /// immediately; Edge would add a round trip before every short sound.
    private func speakKana(_ text: String) {
        var configuration = model.speechConfiguration(for: .japanese)
        configuration.engine = .apple
        configuration.appleRate = min(configuration.appleRate, 0.6)
        model.speech.speakText(text, configuration: configuration)
    }

    private func finish(_ game: CollectionGame) {
        model.recordGameFinish(
            game.mode,
            clearedID: game.clearedID,
            weekly: game.weekly
        )
    }

    private func eyebrow(for game: CollectionGame) -> String {
        if let weekly = game.weekly, let index = game.stepIndex {
            return L("이번 주 도전 · %@ · %d / %d", weekly.theme.title, index + 1, weekly.stepCount)
        }
        if let board = game.curated {
            return L("短編集 · %d장", board.chapter)
        }
        return L("한 판")
    }

    private func usesSpeech(_ mode: GameMode) -> Bool {
        mode == .kanaListen || mode == .kanaBingo
    }

    private func close() {
        if let mode = model.activeGame?.mode, usesSpeech(mode) {
            model.speech.stop()
        }
        dismissWindow(id: "game")
        model.activateMainWindow()
    }
}

// MARK: - Shared copy

extension GameMode {
    var playTitle: String {
        switch self {
        case .kanaMatch: return L("가나 짝")
        case .wordMatch: return L("단어 짝")
        case .sentenceScramble: return L("문장 조각")
        case .kanaPath: return L("글자 길")
        case .hiddenFind: return L("숨은 글자")
        case .sentenceWorkshop: return L("문장 공작소")
        case .wordChain: return L("단어 사슬")
        case .kanaListen: return L("소리 글자")
        case .sentenceRecall: return L("어디서 봤더라")
        case .spotDiff: return L("틀린 글자")
        case .memory: return L("기억 뒤집기")
        case .kanaBingo: return L("가나 빙고")
        }
    }

    var playBlurb: String {
        switch self {
        case .kanaMatch: return L("만난 글자로 짝을 맞춰요. 점수는 없어요.")
        case .wordMatch: return L("읽던 글에서 만난 단어로 놀아요.")
        case .sentenceScramble: return L("읽던 문장을 원래 순서로 놓아 보세요.")
        case .kanaPath: return L("모음이나 자음이 같은 글자로 길을 이어요.")
        case .hiddenFind: return L("읽던 글 속에서 같은 글자를 찾아요.")
        case .sentenceWorkshop: return L("조각을 놓아 자연스러운 문장을 만들어요.")
        case .wordChain: return L("끝 글자로 시작하는 단어를 이어요.")
        case .kanaListen: return L("읽어 주는 글자를 듣고 골라 보세요.")
        case .sentenceRecall: return L("읽었던 문장이 어느 글에서 나왔는지 떠올려요.")
        case .spotDiff: return L("읽던 문장에서 바뀐 글자 하나를 찾아요.")
        case .memory: return L("만난 짝을 뒤집어 기억해요.")
        case .kanaBingo: return L("읽어 주는 글자를 5×5 칸에서 찾아요.")
        }
    }

    var playSymbol: String {
        switch self {
        case .kanaMatch: return "character.textbox"
        case .wordMatch: return "bookmark"
        case .sentenceScramble: return "text.badge.plus"
        case .kanaPath: return "square.grid.3x3"
        case .hiddenFind: return "magnifyingglass"
        case .sentenceWorkshop: return "text.append"
        case .wordChain: return "link"
        case .kanaListen: return "speaker.wave.2"
        case .sentenceRecall: return "text.book.closed"
        case .spotDiff: return "character.cursor.ibeam"
        case .memory: return "rectangle.on.rectangle"
        case .kanaBingo: return "square.grid.5x5"
        }
    }
}
