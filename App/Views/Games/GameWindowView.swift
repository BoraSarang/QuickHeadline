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
                    GameBoardPanel {
                        GameContainerView(game: game) { close() }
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
                Text(L("한 판"))
                    .font(QNFont.caption(9).weight(.semibold))
                    .tracking(3)
                    .foregroundStyle(QNGameColor.gold)
                Text(game.mode.playTitle)
                    .font(.system(size: 31, weight: .bold, design: .serif))
                    .foregroundStyle(QNGameColor.paper)
                Text(game.mode.playBlurb)
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNGameColor.mist)
            }
            Spacer(minLength: 18)
            if game.content.availableModes.count > 1 {
                modeTabs(game)
            }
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

    private func modeTabs(_ game: CollectionGame) -> some View {
        HStack(spacing: 5) {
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
                    .padding(.horizontal, 10)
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
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 18) {
            HankoStamp(text: "遊", size: 64)
            Text(L("아직 고른 놀이가 없어요"))
                .font(.system(size: 25, weight: .bold, design: .serif))
                .foregroundStyle(QNGameColor.paper)
            Text(L("글자 도감에서 한 판을 골라 주세요."))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.mist)
            Button(L("도감으로")) { close() }
                .buttonStyle(QNGamePrimaryButtonStyle())
                .padding(.top, 4)
        }
    }

    // MARK: - Actions

    private func switchMode(_ mode: GameMode, in game: CollectionGame) {
        guard mode != game.mode else { return }
        lastPlayedGameRaw = mode.rawValue
        model.activeGame = CollectionGame(mode: mode, content: game.content)
    }

    private func close() {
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
        }
    }

    var playBlurb: String {
        switch self {
        case .kanaMatch: return L("만난 글자로 짝을 맞춰요. 점수는 없어요.")
        case .wordMatch: return L("내가 눌렀던 단어로 놀아요.")
        case .sentenceScramble: return L("읽던 문장을 원래 순서로 놓아 보세요.")
        }
    }

    var playSymbol: String {
        switch self {
        case .kanaMatch: return "character.textbox"
        case .wordMatch: return "bookmark"
        case .sentenceScramble: return "text.badge.plus"
        }
    }
}
