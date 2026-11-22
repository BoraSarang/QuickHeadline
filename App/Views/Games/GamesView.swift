import SwiftUI
import QuickHeadlineCore

/// The "한 판" lobby. It appears in the sidebar once the reader has actually
/// read something, and works in both languages: Japanese leads with kana
/// games, English with words and sentences.
struct GamesView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @State private var showingOtherGames = false
    @State private var expandedChapter: Int? = 1
    @ObservedObject private var progress = GameProgressStore.shared
    @AppStorage("games.lastPlayed") private var lastPlayedGameRaw = ""

    var body: some View {
        let content = model.gameContent
        let recommended = content.recommendedMode(
            lastPlayed: GameMode(rawValue: lastPlayedGameRaw)
        )
        let challenge = model.dailyChallenge
        let weekly = model.weeklyChallenge

        return VStack(spacing: 0) {
            header(content: content)
            divider
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let recommended {
                        if let challenge {
                            dailyCard(challenge, content: content)
                        }
                        weeklyCard(weekly, content: content)
                        bookmarkSection
                        curatedSection(content: content)
                        recommendedCard(recommended, content: content)
                        if content.availableModes.count > 1 {
                            otherGames(content: content, recommended: recommended)
                        }
                    } else {
                        emptyState
                    }
                    footnote
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 36)
            }
        }
        .background(QNColor.bg)
        .onAppear {
            if let next = CuratedCatalog.nextBoard(
                cleared: progress.clearedBoards,
                stars: progress.stars
            ) {
                expandedChapter = next.chapter
            }
        }
    }

    // MARK: - Header

    private func header(content: GameContent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("한 판"))
                        .font(QNFont.display(26))
                        .foregroundStyle(QNColor.text)
                    Text(L("읽은 것과 누른 것만으로 조용히 놀아요."))
                        .font(QNFont.caption(11.5))
                        .foregroundStyle(QNColor.muted)
                }
                Spacer()
                HStack(spacing: 10) {
                    starBadge
                    Text(materialSummary(content: content))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private func materialSummary(content: GameContent) -> String {
        let words = content.wordPairs.count
        let read = model.openedArticleIDs.count
        if model.settings.selectedLanguage.usesCharacterCoverage {
            return L("만난 글자 %d자 · 만난 단어 %d개 · 읽은 글 %d편", model.knownCharacterCount, words, read)
        }
        return L("만난 단어 %d개 · 읽은 글 %d편", words, read)
    }

    private var starBadge: some View {
        Group {
            if progress.stars > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9, weight: .semibold))
                    Text(L("별 %d", progress.stars))
                        .font(QNFont.caption(10.5).weight(.medium))
                }
                .foregroundStyle(QNColor.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(QNColor.accent.opacity(0.10))
                )
                .accessibilityLabel(Text(L("모은 별 %d개", progress.stars)))
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(QNColor.line).frame(height: 1)
    }

    // MARK: - Today's challenge

    private func dailyCard(_ challenge: DailyChallenge, content: GameContent) -> some View {
        let stamped = progress.stamp(for: challenge.dateKey) != nil
        return QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("오늘의 도전"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.jade)
                        .textCase(.uppercase)
                        .tracking(0.7)
                    Text(challenge.mode.playTitle)
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    if stamped {
                        Label(L("오늘 했어요"), systemImage: "checkmark.seal.fill")
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNColor.jade)
                            .labelStyle(.titleAndIcon)
                    }
                }

                Text(gameInvitation(challenge.mode, content: content))
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                    .fixedSize(horizontal: false, vertical: true)

                stampGrid(for: Date())

                HStack {
                    Spacer()
                    Button(stamped ? L("한 번 더") : L("도전하기")) {
                        start(challenge.mode, content: content)
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                }
            }
        }
    }

    /// The month's stamps as small dots. There is no streak count: a missed day
    /// simply stays empty.
    private func stampGrid(for date: Date) -> some View {
        let calendar = Calendar.current
        let dateKey = DailyChallenge.dateKey(for: date, calendar: calendar)
        let prefix = String(dateKey.prefix(7))
        let stamps = progress.stamps(inMonthOf: date, calendar: calendar)
        let days = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let today = calendar.component(.day, from: date)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L("이번 달 도장"))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.muted)
                Spacer()
                Text(L("%d개", stamps.count))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(14), spacing: 5), count: 7),
                alignment: .leading,
                spacing: 5
            ) {
                ForEach(1...days, id: \.self) { day in
                    let key = String(format: "%@-%02d", prefix, day)
                    let stamped = stamps[key] != nil
                    stampDot(stamped: stamped, isToday: day == today)
                        .accessibilityLabel(
                            Text(stamped ? L("%d일 도장", day) : L("%d일", day))
                        )
                }
            }
        }
    }

    private func stampDot(stamped: Bool, isToday: Bool) -> some View {
        Circle()
            .fill(stamped ? QNColor.jade : QNColor.surface2)
            .overlay(
                Circle().strokeBorder(
                    isToday ? QNColor.accent : QNColor.line,
                    lineWidth: isToday ? 1.4 : 0.8
                )
            )
            .frame(width: 12, height: 12)
    }

    // MARK: - Recommended

    private func recommendedCard(_ mode: GameMode, content: GameContent) -> some View {
        QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("오늘의 한 판"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.accent)
                        .textCase(.uppercase)
                        .tracking(0.7)
                    Text(gameMeta(mode, content: content))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                }

                Text(gameInvitation(mode, content: content))
                    .font(QNFont.title(18))
                    .foregroundStyle(QNColor.text)
                    .fixedSize(horizontal: false, vertical: true)

                Text(gameDetail(mode))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)

                HStack {
                    Spacer()
                    Button(L("놀기")) { start(mode, content: content) }
                        .buttonStyle(QNPrimaryButtonStyle())
                }
            }
        }
    }

    // MARK: - This week

    private func weeklyCard(_ challenge: WeeklyChallenge, content: GameContent) -> some View {
        let cleared = progress.clearedBoards
        let done = challenge.completedCount(cleared: cleared)
        let complete = challenge.isComplete(cleared: cleared)

        return QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L("이번 주 도전"))
                        .font(QNFont.caption(10.5).weight(.semibold))
                        .foregroundStyle(QNColor.accent)
                        .textCase(.uppercase)
                        .tracking(0.7)
                    Text(challenge.theme.title)
                        .font(QNFont.caption(10.5).weight(.medium))
                        .foregroundStyle(QNColor.muted)
                    Spacer()
                    Text(L("%d / %d", done, challenge.stepCount))
                        .font(QNFont.caption(10).weight(.medium).monospacedDigit())
                        .foregroundStyle(complete ? QNColor.jade : QNColor.faint)
                }

                Text(challenge.theme.subtitle)
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                    .fixedSize(horizontal: false, vertical: true)

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                    spacing: 8
                ) {
                    ForEach(challenge.steps.indices, id: \.self) { index in
                        weeklyStepChip(
                            challenge,
                            index: index,
                            cleared: cleared,
                            content: content
                        )
                    }
                }

                HStack(spacing: 8) {
                    if complete {
                        Label(L("栞 한 장을 받았어요"), systemImage: "bookmark.fill")
                            .font(QNFont.caption(10.5).weight(.medium))
                            .foregroundStyle(QNColor.jade)
                            .labelStyle(.titleAndIcon)
                    } else {
                        Text(L("세 판을 끝내면 栞 한 장이 남아요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                    }
                    Spacer()
                    if let next = challenge.nextStepIndex(cleared: cleared) {
                        Button(L("이어서")) {
                            startWeekly(challenge, step: next, content: content)
                        }
                        .buttonStyle(QNSecondaryButtonStyle())
                    } else if complete {
                        Button(L("한 번 더")) {
                            startWeekly(challenge, step: 0, content: content)
                        }
                        .buttonStyle(QNSecondaryButtonStyle())
                    }
                }
            }
        }
    }

    private func weeklyStepChip(
        _ challenge: WeeklyChallenge,
        index: Int,
        cleared: Set<String>,
        content: GameContent
    ) -> some View {
        let board = challenge.steps[index]
        let done = cleared.contains(challenge.stepID(index))

        return Button {
            startWeekly(challenge, step: index, content: content)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text("\(index + 1)")
                        .font(QNFont.caption(9).weight(.bold).monospacedDigit())
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    Image(systemName: done ? "checkmark.seal.fill" : "play.circle")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(done ? QNColor.jade : QNColor.accent)
                }
                Text(board.title)
                    .font(QNFont.caption(11.5).weight(.medium))
                    .foregroundStyle(QNColor.text)
                    .lineLimit(1)
                Text(board.subtitle)
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(QNColor.surface.opacity(0.9))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        done ? QNColor.jade.opacity(0.35) : QNColor.line,
                        lineWidth: 0.8
                    )
            )
        }
        .buttonStyle(.plain)
        .help(board.subtitle)
        .accessibilityLabel(Text(L("%@ · %@", board.title, board.subtitle)))
    }

    // MARK: - Bookmark album

    private var bookmarkSection: some View {
        let bookmarks = progress.bookmarks
            .compactMap { WeeklyCatalog.bookmark(for: $0) }
            .sorted { $0.weekKey > $1.weekKey }

        return Group {
            if !bookmarks.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(L("栞帖"))
                            .font(QNFont.caption(10.5).weight(.semibold))
                            .foregroundStyle(QNColor.jade)
                            .textCase(.uppercase)
                            .tracking(0.7)
                        Text(L("%d장", bookmarks.count))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                        Spacer()
                    }

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(bookmarks) { bookmark in
                                bookmarkCard(bookmark)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }

    private func bookmarkCard(_ bookmark: CollectedBookmark) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(QNColor.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(bookmark.theme.title)
                    .font(QNFont.body(12.5).weight(.medium))
                    .foregroundStyle(QNColor.text)
                Text(weekLabel(bookmark.weekStart))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 0.8)
        )
        .accessibilityLabel(Text(L("%@ · %@", bookmark.theme.title, weekLabel(bookmark.weekStart))))
    }

    private func weekLabel(_ date: Date?) -> String {
        guard let date else { return "" }
        let components = Calendar.current.dateComponents([.month, .day], from: date)
        return L("%d월 %d일 주", components.month ?? 1, components.day ?? 1)
    }

    // MARK: - Curated collection

    private func curatedSection(content: GameContent) -> some View {
        let cleared = progress.clearedBoards
        let done = CuratedCatalog.clearedTotal(cleared)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L("정해진 판"))
                    .font(QNFont.caption(10.5).weight(.semibold))
                    .foregroundStyle(QNColor.accent)
                    .textCase(.uppercase)
                    .tracking(0.7)
                Text(L("短編集 · %d / %d", done, CuratedCatalog.boardCount))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                Spacer()
                if let next = CuratedCatalog.nextBoard(cleared: cleared, stars: progress.stars) {
                    Button(L("이어서")) { startCurated(next, content: content) }
                        .buttonStyle(QNSecondaryButtonStyle())
                }
            }

            VStack(spacing: 6) {
                ForEach(CuratedCatalog.chapters) { chapter in
                    chapterRow(chapter, content: content)
                }
            }
        }
    }

    private func chapterRow(_ chapter: CuratedChapter, content: GameContent) -> some View {
        let cleared = progress.clearedBoards
        let boards = CuratedCatalog.boards(inChapter: chapter.number)
        let open = CuratedCatalog.isChapterOpen(chapter, stars: progress.stars)
        let done = CuratedCatalog.clearedCount(inChapter: chapter.number, cleared: cleared)
        let complete = CuratedCatalog.isChapterComplete(chapter.number, cleared: cleared)
        let expanded = expandedChapter == chapter.number

        return VStack(spacing: 0) {
            Button {
                guard open else { return }
                withAnimation(.easeOut(duration: 0.16)) {
                    expandedChapter = expanded ? nil : chapter.number
                }
            } label: {
                HStack(spacing: 10) {
                    chapterBadge(chapter, open: open, complete: complete)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(chapter.title)
                            .font(QNFont.body(13).weight(.medium))
                            .foregroundStyle(open ? QNColor.text : QNColor.muted)
                        Text(open
                            ? chapter.subtitle
                            : L("별 %d개를 모으면 열려요", chapter.starRequirement))
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNColor.faint)
                    }
                    Spacer()
                    Text(L("%d / %d", done, boards.count))
                        .font(QNFont.caption(10).weight(.medium).monospacedDigit())
                        .foregroundStyle(complete ? QNColor.jade : QNColor.faint)
                    if open {
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(QNColor.faint)
                    } else {
                        Image(systemName: "lock")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(QNColor.faint)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L("%@ · %d / %d", chapter.title, done, boards.count)))

            if expanded, open {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3),
                    spacing: 8
                ) {
                    ForEach(boards) { board in
                        boardChip(board, content: content)
                    }
                }
                .padding(.top, 8)
                .padding(.horizontal, 2)
                .padding(.bottom, 2)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.5))
        )
    }

    private func chapterBadge(
        _ chapter: CuratedChapter,
        open: Bool,
        complete: Bool
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(complete ? QNColor.jadeSoft : (open ? QNColor.accentSoft : QNColor.surface2))
            if complete {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(QNColor.jade)
            } else if open {
                Text("\(chapter.number)")
                    .font(QNFont.caption(10).weight(.bold).monospacedDigit())
                    .foregroundStyle(QNColor.accent)
            } else {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(QNColor.faint)
            }
        }
        .frame(width: 26, height: 26)
    }

    private func boardChip(_ board: CuratedBoard, content: GameContent) -> some View {
        let cleared = progress.isCleared(board.id)
        let open = CuratedCatalog.isBoardOpen(
            board,
            cleared: progress.clearedBoards,
            stars: progress.stars
        )

        return Button {
            startCurated(board, content: content)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text("\(board.index + 1)")
                        .font(QNFont.caption(9).weight(.bold).monospacedDigit())
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    Image(systemName: cleared
                        ? "checkmark.seal.fill"
                        : (open ? "play.circle" : "lock"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(cleared ? QNColor.jade : (open ? QNColor.accent : QNColor.faint))
                }
                Text(board.title)
                    .font(QNFont.caption(11.5).weight(.medium))
                    .foregroundStyle(open ? QNColor.text : QNColor.muted)
                    .lineLimit(1)
                Text(board.subtitle)
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(QNColor.surface.opacity(open ? 0.9 : 0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        cleared ? QNColor.jade.opacity(0.35) : QNColor.line,
                        lineWidth: 0.8
                    )
            )
            .opacity(open ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!open)
        .help(open ? board.subtitle : L("이전 판을 먼저 끝내면 열려요"))
        .accessibilityLabel(Text(L("%@ · %@", board.title, board.subtitle)))
    }

    // MARK: - Other games

    private func otherGames(content: GameContent, recommended: GameMode) -> some View {
        let others = GameMode.allCases.filter { $0 != recommended }
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeOut(duration: 0.16)) { showingOtherGames.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text(L("다른 놀이"))
                        .font(QNFont.caption(10.5).weight(.medium))
                        .foregroundStyle(QNColor.muted)
                    Spacer()
                    Image(systemName: showingOtherGames ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(QNColor.faint)
                }
                .padding(.top, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showingOtherGames {
                VStack(spacing: 6) {
                    ForEach(others) { mode in
                        otherGameRow(mode, content: content)
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    private func otherGameRow(_ mode: GameMode, content: GameContent) -> some View {
        let availability = content.availability(for: mode)
        return HStack(spacing: 10) {
            Image(systemName: mode.playSymbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(availability.isAvailable ? QNColor.jade : QNColor.faint)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(availability.isAvailable ? QNColor.jadeSoft : QNColor.surface2)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(mode.playTitle)
                    .font(QNFont.body(12.5).weight(.medium))
                    .foregroundStyle(availability.isAvailable ? QNColor.text : QNColor.muted)
                Text(availability.isAvailable ? gameMeta(mode, content: content) : gameRequirement(mode))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer()
            if availability.isAvailable {
                Button(L("놀기")) { start(mode, content: content) }
                    .buttonStyle(QNSecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.5))
        )
    }

    // MARK: - Empty

    private var emptyState: some View {
        QNCard(padding: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("아직 놀 재료가 부족해요."))
                    .font(QNFont.title(16))
                    .foregroundStyle(QNColor.text)
                Text(L("글을 읽거나 궁금한 단어를 누르면 여기에 놀이가 생겨요."))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footnote: some View {
        Text(L("이미 만난 것만 재료로 써요. 점수와 타이머는 없어요."))
            .font(QNFont.caption(10.5))
            .foregroundStyle(QNColor.faint)
            .padding(.top, 2)
    }

    // MARK: - Copy

    private func gameMeta(_ mode: GameMode, content: GameContent) -> String {
        let availability = content.availability(for: mode)
        switch mode {
        case .kanaMatch:
            return L("가나 짝 · %d쌍", availability.pairCount)
        case .wordMatch:
            let language = availability.language ?? content.preferredLanguage
            return L("%@ 단어 %d쌍", language == .japanese ? L("일본어") : L("영어"), availability.pairCount)
        case .sentenceScramble:
            return L("문장 조각 · %d문장", availability.materialCount)
        case .kanaPath:
            return L("글자 길 · %d자", availability.materialCount)
        case .hiddenFind:
            return L("숨은 글자 · %d글", availability.materialCount)
        case .sentenceWorkshop:
            return L("문장 공작소 · %d문장", availability.materialCount)
        case .wordChain:
            return L("단어 사슬 · %d단어", availability.materialCount)
        case .kanaListen:
            return L("소리 글자 · %d자", availability.materialCount)
        case .sentenceRecall:
            return L("어디서 봤더라 · %d문장", availability.materialCount)
        case .spotDiff:
            return L("틀린 글자 · %d문장", availability.materialCount)
        case .memory:
            return L("기억 뒤집기 · %d쌍", availability.pairCount)
        case .kanaBingo:
            return L("가나 빙고 · %d칸", availability.materialCount)
        }
    }

    private func gameInvitation(_ mode: GameMode, content: GameContent) -> String {
        switch mode {
        case .kanaMatch:
            return L("만난 글자 %d자로 짝을 맞춰 볼까요?", content.kanaPairs.count)
        case .wordMatch:
            let language = content.wordLanguage() ?? content.preferredLanguage
            return L("읽던 글에서 만난 %@ 단어로 짝을 맞춰 볼까요?", language == .japanese ? L("일본어") : L("영어"))
        case .sentenceScramble:
            return L("읽던 문장을 다시 조각해 볼까요?")
        case .kanaPath:
            return L("만난 글자 %d자로 소리 길을 이어 볼까요?", content.kanaPathKana.count)
        case .hiddenFind:
            return L("읽던 글 속에서 숨은 글자를 찾아볼까요?")
        case .sentenceWorkshop:
            return L("읽던 문장을 새로 조립해 볼까요?")
        case .wordChain:
            return L("만난 단어로 사슬을 이어 볼까요?")
        case .kanaListen:
            return L("읽어 주는 글자를 듣고 맞춰 볼까요?")
        case .sentenceRecall:
            return L("이 문장, 어느 글에서 읽었더라?")
        case .spotDiff:
            return L("읽던 문장에서 바뀐 글자 하나를 찾아볼까요?")
        case .memory:
            return L("만난 짝 여섯을 뒤집어 기억해 볼까요?")
        case .kanaBingo:
            return L("읽어 주는 글자를 5×5 칸에서 찾아볼까요?")
        }
    }

    private func gameDetail(_ mode: GameMode) -> String {
        switch mode {
        case .kanaMatch: return L("이미 만난 글자만 나와요.")
        case .wordMatch: return L("읽던 글에서 만난 단어만 나와요.")
        case .sentenceScramble: return L("읽은 글의 문장만 나와요.")
        case .kanaPath: return L("모음이나 자음이 같은 글자끼리 이어져요.")
        case .hiddenFind: return L("읽은 글의 본문만 나와요.")
        case .sentenceWorkshop: return L("순서가 여러 가지여도 괜찮아요.")
        case .wordChain: return L("끝 글자로 시작하는 단어만 이어져요.")
        case .kanaListen: return L("만난 가나를 소리로 들려줘요.")
        case .sentenceRecall: return L("읽은 글의 문장과 제목만 나와요.")
        case .spotDiff: return L("비슷하게 생긴 글자로 하나만 바꿔요.")
        case .memory: return L("짝을 뒤집어 맞추면 사라져요.")
        case .kanaBingo: return L("들은 글자를 찾아 한 줄을 채워요.")
        }
    }

    private func gameRequirement(_ mode: GameMode) -> String {
        switch mode {
        case .kanaMatch: return L("가나를 3자 이상 만나면 열려요.")
        case .wordMatch: return L("글에서 만난 단어가 3개 이상이면 열려요.")
        case .sentenceScramble: return L("글을 하나 읽으면 열려요.")
        case .kanaPath: return L("가나를 8자 이상 만나면 열려요.")
        case .hiddenFind: return L("글을 하나 읽으면 열려요.")
        case .sentenceWorkshop: return L("글을 하나 읽으면 열려요.")
        case .wordChain: return L("글에서 만난 단어가 5개 이상이면 열려요.")
        case .kanaListen: return L("가나를 6자 이상 만나면 열려요.")
        case .sentenceRecall: return L("글을 세 편 이상 읽으면 열려요.")
        case .spotDiff: return L("글을 하나 읽으면 열려요.")
        case .memory: return L("만난 글자나 단어가 3쌍 이상이면 열려요.")
        case .kanaBingo: return L("가나를 25자 이상 만나면 열려요.")
        }
    }

    private func start(_ mode: GameMode, content: GameContent) {
        lastPlayedGameRaw = mode.rawValue
        model.activeGame = CollectionGame(mode: mode, content: content)
        openWindow(id: "game")
    }

    private func startCurated(_ board: CuratedBoard, content: GameContent) {
        lastPlayedGameRaw = board.mode.rawValue
        model.activeGame = CollectionGame(mode: board.mode, content: content, curated: board)
        openWindow(id: "game")
    }

    private func startWeekly(_ challenge: WeeklyChallenge, step index: Int, content: GameContent) {
        let board = challenge.steps[index]
        lastPlayedGameRaw = board.mode.rawValue
        model.activeGame = CollectionGame(
            mode: board.mode,
            content: content,
            curated: board,
            weekly: challenge,
            stepIndex: index
        )
        openWindow(id: "game")
    }
}
