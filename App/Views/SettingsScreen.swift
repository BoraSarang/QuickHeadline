import SwiftUI
import AppKit
import QuickHeadlineCore

struct SettingsScreen: View {
    @EnvironmentObject private var model: AppModel

    @State private var confirmingReset = false
    @State private var editingProvider: TranslationProvider?
    @State private var confirmingRetranslate = false
    @State private var retranslateLanguage: ContentLanguage?
    @State private var edgeCache = EdgeTTSCache.info()
    @State private var routeModels: [String: [String]] = [:]
    @State private var loadingRouteLanguages: Set<ContentLanguage> = []

    /// 오른쪽 컨트롤은 탭마다 같은 폭으로 맞춰 세로 정렬을 유지한다.
    private let controlWidth: CGFloat = 220

    private var page: SettingsPage { model.settingsPage }

    var body: some View {
        HStack(spacing: 0) {
            pageList
                .frame(width: 196)
            Rectangle().fill(QNColor.line).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    pageHeader
                    switch page {
                    case .general: generalPage
                    case .language: languagePage
                    case .exposure: exposurePage
                    case .categories: categoriesPage
                    case .reading: readingPage
                    case .collection: collectionPage
                    case .sources: sourcesPage
                    }
                    Spacer(minLength: 20)
                }
                .padding(.horizontal, 26)
                .padding(.top, 24)
                .padding(.bottom, 40)
                .frame(maxWidth: 760, alignment: .leading)
            }
        }
        .background(QNColor.bg)
        .frame(minWidth: 940, minHeight: 620)
        .onAppear { edgeCache = EdgeTTSCache.info() }
        .alert(L("온보딩을 다시 볼까요?"), isPresented: $confirmingReset) {
            Button(L("취소"), role: .cancel) {}
            Button(L("다시 보기"), role: .destructive) {
                model.updateSettings { $0.hasOnboarded = false }
            }
        } message: {
            Text(L("모은 글과 글자는 그대로 남아요. 관심사와 노출 리듬만 다시 고릅니다."))
        }
    }

    // MARK: - Side list

    private var pageList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("설정"))
                .font(QNFont.title(18))
                .foregroundStyle(QNColor.text)
                .padding(.horizontal, 18)
                .padding(.top, 22)
                .padding(.bottom, 14)

            VStack(spacing: 2) {
                ForEach(SettingsPage.allCases) { item in
                    Button {
                        model.settingsPage = item
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 11, weight: .medium))
                                .frame(width: 16)
                            Text(item.title)
                                .font(QNFont.body(12.5).weight(page == item ? .semibold : .regular))
                            Spacer()
                        }
                        .foregroundStyle(page == item ? QNColor.text : QNColor.textSoft)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                                .fill(page == item ? QNColor.surface2 : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: QN.rSM, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 9))
                    Text(L("알림 센터를 쓰지 않아요"))
                        .font(QNFont.caption(9.5))
                }
                .foregroundStyle(QNColor.faint)
                Text(L("본문은 이 Mac에만 저장돼요."))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .background(QNColor.surface.opacity(0.45))
    }

    // MARK: - Header

    private var pageHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title)
                    .font(QNFont.display(23))
                    .foregroundStyle(QNColor.text)
                Text(headerDetail)
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
            }
            Spacer()
            statusBadge
        }
    }

    private var headerDetail: String {
        switch page {
        case .general: return L("앱 정보와 조용한 기본값을 확인해요.")
        case .language: return L("읽을 언어와 언어별 번역 엔진을 정해요.")
        case .exposure: return L("얼마나 자주, 어떤 언어로 보여줄지 정해요.")
        case .categories: return L("이 주제의 글만 모아요.")
        case .reading: return L("3줄 표시와 읽어주기를 정해요.")
        case .collection: return L("새 글 확인과 보관 방식을 정해요.")
        case .sources: return L("공개 RSS와 기사만, 하나의 큐로 천천히 확인해요.")
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(model.isPaused || model.isSnoozed ? QNColor.faint : QNColor.jade)
                .frame(width: 5, height: 5)
            Text(model.statusText)
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNColor.muted)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(QNColor.surface2))
    }

    // MARK: - General

    private var generalPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("상태"), detail: L("다음 소식 %@", model.nextExposureText)) {
                VStack(alignment: .leading, spacing: 7) {
                    infoRow(L("조용한 시간"), value: model.settings.quietHoursEnabled ? "\(hourLabel(model.settings.quietStartHour))–\(hourLabel(model.settings.quietEndHour))" : L("꺼짐"))
                    infoRow(L("수집"), value: model.isCollecting ? L("모으는 중") : L("다음 확인 %@", model.nextCollectionText))
                    infoRow(L("본문 캐시"), value: cacheSizeText)
                    infoRow(L("버전"), value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")
                }
            }

            card(title: L("조용한 기본값"), detail: L("알림·배지·점수·강제 알림 없음")) {
                VStack(alignment: .leading, spacing: 6) {
                    bullet(L("메뉴바에만 상주해요. 앱 창을 닫아도 계속돼요."))
                    bullet(L("새 글은 알림 센터가 아니라 화면 위 3줄 카드로만 나타나요."))
                    bullet(L("읽지 않아도 글을 삭제하지 않아요. 오래된 본문만 정리해요."))
                    bullet(L("글자는 재생하거나 단어를 누를 때만 자동으로 담겨요."))
                    bullet(L("note.com의 공개 RSS와 공개 기사만 읽어요. /api·/search는 쓰지 않아요."))
                }
            }

            card(title: L("데이터"), detail: L("이 Mac 안에서만")) {
                HStack(spacing: 8) {
                    Button(L("본문 캐시 비우기")) {
                        model.clearBodyCache()
                    }
                    .buttonStyle(QNSecondaryButtonStyle())

                    Button(L("온보딩 다시 보기")) {
                        confirmingReset = true
                    }
                    .buttonStyle(QNSecondaryButtonStyle())

                    Spacer()

                    Button(L("지금 저장")) {
                        model.saveNow()
                        model.showToast(L("저장했어요"))
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                }
                Text(L("저장 위치: ~/Library/Application Support/QuickHeadline/data.json"))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
                    .padding(.top, 7)
            }

            card(title: L("정보"), detail: "MIT License") {
                VStack(alignment: .leading, spacing: 5) {
                    Text("QuickHeadline 0.1.0")
                        .font(QNFont.body(12))
                        .foregroundStyle(QNColor.textSoft)
                    Text(L("macOS 26 이상 · Apple Silicon · 외부 수집 라이브러리 없음"))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Text(L("© 2026 Borasarang. 모든 앱 스토어에 배포하지 않아요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
            }
        }
    }

    private var cacheSizeText: String {
        let manager = FileManager.default
        guard let dir = try? QNPaths.articlesDirectory(),
              let files = try? manager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) else {
            return "—"
        }
        var total: Int64 = 0
        for file in files {
            let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            total += Int64(size)
        }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    // MARK: - Exposure

    private var exposurePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("리듬"), detail: L("가장 중요한 설정")) {
                VStack(alignment: .leading, spacing: 14) {
                    labeledRow(L("노출 간격"), detail: L("새 글이 있을 때만, 이 간격으로 한 번씩")) {
                        Picker("", selection: binding(\.intervalMinutes)) {
                            ForEach([15, 30, 60, 120], id: \.self) { minutes in
                                Text(minutes >= 60 ? L("%d시간", minutes / 60) : L("%d분", minutes)).tag(minutes)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: controlWidth)
                    }

                    labeledRow(L("유지 시간"), detail: L("이 시간이 지나면 슬라이드로 사라져요")) {
                        Picker("", selection: binding(\.holdSeconds)) {
                            ForEach([8, 12, 20], id: \.self) { seconds in
                                Text(L("%d초", seconds)).tag(seconds)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: controlWidth)
                    }

                    TimelineView(.periodic(from: .now, by: 10)) { _ in
                        Text(L("다음 소식은 %@ 예요. 새 글이 없으면 아무것도 띄우지 않아요.", model.nextExposureText))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                    }

                    HStack(spacing: 8) {
                        Button(L("지금 하나 보기")) {
                            model.scheduler.showNow(manual: true)
                        }
                        .buttonStyle(QNPrimaryButtonStyle())

                        if model.isPaused || model.isSnoozed {
                            Button(L("다시 시작")) {
                                model.resume()
                            }
                            .buttonStyle(QNSecondaryButtonStyle())
                        } else {
                            Button(L("일시정지")) {
                                model.pause()
                            }
                            .buttonStyle(QNSecondaryButtonStyle())
                        }

                        Button(L("30분 동안 쉬기")) {
                            model.snooze(minutes: 30)
                        }
                        .buttonStyle(QNSecondaryButtonStyle())
                        Spacer()
                    }
                    .padding(.top, 2)
                }
            }

            card(title: L("플로팅 카드"), detail: L("선택한 탭과 상관없이 영어·일본어")) {
                VStack(alignment: .leading, spacing: 14) {
                    labeledRow(L("화면 위치"), detail: L("포커스를 빼앗지 않는 패널로 띄워요")) {
                        Picker("", selection: binding(\.floatingCorner)) {
                            Text(L("우측 상단")).tag("topRight")
                            Text(L("우측 하단")).tag("bottomRight")
                            Text(L("좌측 상단")).tag("topLeft")
                            Text(L("좌측 하단")).tag("bottomLeft")
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: controlWidth)
                    }

                    labeledRow(L("언어 방식"), detail: floatingLanguageDetail) {
                        Picker("", selection: binding(\.floatingLanguageMode)) {
                            Text(L("로테이션")).tag(FloatingLanguageMode.rotation)
                            Text(L("무작위")).tag(FloatingLanguageMode.random)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: controlWidth)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 10))
                            .foregroundStyle(QNColor.jade)
                        Text(L("마지막으로 띄운 글의 언어를 기준으로 다음 언어를 골라요. 카드의 '다시 읽기'로 제목을 다시 들을 수 있어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }

            card(title: L("조용히 있을 때"), detail: L("방해하지 않는 게 기본")) {
                VStack(alignment: .leading, spacing: 6) {
                    toggleRow(L("조용한 시간"), detail: quietDetail, isOn: binding(\.quietHoursEnabled))
                    if model.settings.quietHoursEnabled {
                        HStack(spacing: 8) {
                            Picker("", selection: binding(\.quietStartHour)) {
                                ForEach(0..<24, id: \.self) { hour in
                                    Text(hourLabel(hour)).tag(hour)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 92)
                            Text("–")
                                .foregroundStyle(QNColor.muted)
                            Picker("", selection: binding(\.quietEndHour)) {
                                ForEach(0..<24, id: \.self) { hour in
                                    Text(hourLabel(hour)).tag(hour)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 92)
                            Spacer()
                        }
                        .padding(.leading, 2)
                        .padding(.bottom, 4)
                    }
                    toggleRow(L("집중 모드"), detail: L("집중 모드가 켜져 있으면 건너뛰기"), isOn: focusBinding)
                    toggleRow(L("전체 화면 앱"), detail: L("전체 화면 위에는 띄우지 않기"), isOn: binding(\.skipFullscreen))
                    toggleRow(L("배터리 절약 모드"), detail: L("배터리가 부족하면 노출을 쉬어요"), isOn: binding(\.skipLowPower))
                    toggleRow(L("동작 줄이기"), detail: L("슬라이드 대신 부드러운 페이드"), isOn: binding(\.reduceMotion))
                }
            }
        }
    }

    private var floatingLanguageDetail: String {
        switch model.settings.floatingLanguageMode {
        case .rotation: return L("영어 → 일본어 → 영어 순서로")
        case .random: return L("영어·일본어 중 무작위로, 같은 언어가 연속되지 않게")
        }
    }

    private var quietDetail: String {
        model.settings.quietHoursEnabled
            ? L("%@–%@에는 플로팅을 띄우지 않아요", hourLabel(model.settings.quietStartHour), hourLabel(model.settings.quietEndHour))
            : L("이 시간에는 플로팅을 띄우지 않아요")
    }

    private var focusBinding: Binding<Bool> {
        Binding(
            get: { model.settings.focusAware },
            set: { model.setFocusAware($0) }
        )
    }

    // MARK: - Language

    private var languagePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("콘텐츠 언어"), detail: L("%d개 사용", model.availableLanguages.count)) {
                VStack(spacing: 6) {
                    ForEach(ContentLanguage.allCases, id: \.self) { language in
                        languageRow(language)
                    }
                }
                Text(L("두 언어를 함께 켜면 각자의 소스에서 따로 모아요. 사이드바에서 읽을 언어를 바꿀 수 있어요."))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                    .padding(.top, 9)
            }

            card(title: L("언어별 번역"), detail: translationSubtitle) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("언어마다 다른 프로바이더와 모델을 쓸 수 있어요. 예를 들어 일본어는 Apple Translation, 영어는 원격 모델로 나눌 수 있어요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 6) {
                        ForEach(model.availableLanguages, id: \.self) { language in
                            routeRow(language)
                        }
                    }

                    if let notice = model.translationNotice {
                        Label(notice, systemImage: "exclamationmark.triangle.fill")
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNColor.gold)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !model.translationAvailable,
                       model.availableLanguages.contains(where: {
                           model.translationProvider(for: $0)?.type == .appleFM
                       }) {
                        Text(L("번역 언어팩이 없어 뜻 준비 중으로 표시돼요."))
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNColor.gold)
                    }
                }
            }

            card(title: L("프로바이더"), detail: L("연결과 모델 설정")) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(spacing: 6) {
                        ForEach(model.translationProviders.providers) { provider in
                            providerRow(provider)
                        }
                    }

                    HStack(spacing: 8) {
                        Menu {
                            Button {
                                editingProvider = TranslationProvider.newProvider(
                                    type: .ollama,
                                    existing: model.translationProviders.providers
                                )
                            } label: {
                                Label(L("Ollama (로컬)"), systemImage: "desktopcomputer")
                            }
                            Button {
                                editingProvider = TranslationProvider.newProvider(
                                    type: .openAICompatible,
                                    existing: model.translationProviders.providers
                                )
                            } label: {
                                Label(L("OpenAI 호환 (원격)"), systemImage: "network")
                            }
                        } label: {
                            Label(L("프로바이더 추가"), systemImage: "plus")
                                .font(QNFont.caption(11.5).weight(.medium))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()

                        Spacer()

                        if model.isTranslating {
                            HStack(spacing: 5) {
                                ProgressView().controlSize(.small)
                                Text(L("번역 중"))
                                    .font(QNFont.caption(10.5))
                                    .foregroundStyle(QNColor.faint)
                            }
                        }

                        Button(L("지금 번역해 보기")) {
                            Task { await model.translatePending(limit: 2) }
                        }
                        .buttonStyle(QNSecondaryButtonStyle())

                        Menu {
                            Button(L("일본어 다시 번역")) {
                                retranslateLanguage = .japanese
                                confirmingRetranslate = true
                            }
                            Button(L("영어 다시 번역")) {
                                retranslateLanguage = .english
                                confirmingRetranslate = true
                            }
                            Divider()
                            Button(L("전체 다시 번역"), role: .destructive) {
                                retranslateLanguage = nil
                                confirmingRetranslate = true
                            }
                        } label: {
                            Label(L("다시 번역"), systemImage: "arrow.triangle.2.circlepath")
                                .font(QNFont.caption(11.5).weight(.medium))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .disabled(model.isTranslating)
                    }

                    Text(L("프로바이더를 끄면 그 언어는 다음 사용 가능한 프로바이더로 넘어가요. 원격 연결이 실패하면 Apple Translation으로 한 번 더 시도해요."))
                        .font(QNFont.caption(10))
                        .foregroundStyle(QNColor.faint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .onAppear {
            for language in model.availableLanguages {
                loadRouteModels(language)
            }
        }
        .sheet(item: $editingProvider) { provider in
            ProviderEditorSheet(
                provider: provider,
                isNew: !model.translationProviders.providers.contains(where: { $0.id == provider.id })
            )
            .environmentObject(model)
        }
        .confirmationDialog(retranslateTitle, isPresented: $confirmingRetranslate) {
            Button(L("다시 번역"), role: .destructive) {
                Task { await model.retranslateAll(language: retranslateLanguage) }
            }
            Button(L("취소"), role: .cancel) {}
        } message: {
            Text(L("저장된 뜻을 지우고 언어별로 선택한 엔진으로 다시 만듭니다. 원격 API는 사용량이 청구될 수 있어요."))
        }
    }

    // MARK: - Language routes

    private func routeRow(_ language: ContentLanguage) -> some View {
        let route = model.translationProviders.route(for: language)
        let provider = model.translationProvider(for: language)
        let models = routeModels[language.rawValue] ?? []
        let isRemote = provider?.type != .appleFM
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Text(language == .japanese ? "あ" : "A")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(QNColor.accentInk)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(QNColor.accent)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(language == .japanese ? L("일본어") : L("영어"))
                        .font(QNFont.body(12.5).weight(.medium))
                        .foregroundStyle(QNColor.text)
                    Text(provider.map(providerSubtitle) ?? L("사용할 프로바이더가 없어요"))
                        .font(QNFont.caption(10))
                        .foregroundStyle(QNColor.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 8)
                Picker("", selection: Binding(
                    get: { provider?.id ?? "" },
                    set: { id in
                        model.setTranslationProvider(id, for: language)
                        loadRouteModels(language)
                    }
                )) {
                    ForEach(model.translationProviders.enabledProviders) { item in
                        Text(item.name).tag(item.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: controlWidth)
                .disabled(model.translationProviders.enabledProviders.isEmpty)
            }

            if isRemote, let provider {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Button {
                        loadRouteModels(language)
                    } label: {
                        if loadingRouteLanguages.contains(language) {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(QNColor.muted)
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: 22, height: 22)
                    .help(L("모델 목록 새로고침"))

                    Text(L("모델"))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.muted)

                    Picker("", selection: Binding(
                        get: { route.model },
                        set: { model.setTranslationModel($0, for: language) }
                    )) {
                        Text(provider.model.isEmpty ? L("프로바이더 기본값") : L("기본값 · %@", provider.model))
                            .tag("")
                        ForEach(modelOptions(models, current: route.model), id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: controlWidth - 34 - 8)
                }

                HStack(spacing: 5) {
                    Image(systemName: appleFallbackAvailable ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.system(size: 9))
                        .foregroundStyle(appleFallbackAvailable ? QNColor.jade : QNColor.gold)
                    Text(appleFallbackAvailable
                         ? L("연결에 실패하면 Apple Translation으로 대신 번역해요.")
                         : L("Apple Translation이 꺼져 있어 폴백 없이 멈출 수 있어요."))
                        .font(QNFont.caption(9.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 34)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.45))
        )
    }

    private var appleFallbackAvailable: Bool {
        model.translationProviders.providers.contains {
            $0.id == TranslationProvider.appleID && $0.enabled
        }
    }

    /// 불러온 목록에 없는 직접 입력 모델도 선택지에 남겨 둔다.
    private func modelOptions(_ models: [String], current: String) -> [String] {
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !models.contains(trimmed) else { return models }
        return [trimmed] + models
    }

    private func loadRouteModels(_ language: ContentLanguage) {
        guard let provider = model.translationProvider(for: language),
              provider.type != .appleFM else {
            routeModels[language.rawValue] = []
            return
        }
        guard !loadingRouteLanguages.contains(language) else { return }
        loadingRouteLanguages.insert(language)
        Task {
            let result = await model.fetchModels(for: provider)
            loadingRouteLanguages.remove(language)
            if case .success(let names) = result {
                routeModels[language.rawValue] = names
            }
        }
    }

    private var translationSubtitle: String {
        let parts = model.availableLanguages.compactMap { language -> String? in
            guard let provider = model.translationProvider(for: language) else { return nil }
            let title = provider.type == .appleFM ? provider.type.displayTitle : provider.name
            return "\(language == .japanese ? "日" : "EN") \(title)"
        }
        return parts.isEmpty ? L("사용할 프로바이더가 없어요") : parts.joined(separator: " · ")
    }

    private func languageRow(_ language: ContentLanguage) -> some View {
        let enabled = model.settings.enabledLanguages.contains(language)
        let selected = model.settings.selectedLanguage == language
        return HStack(spacing: 10) {
            Text(language == .japanese ? "あ" : "A")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(selected ? QNColor.accentInk : QNColor.muted)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? QNColor.accent : QNColor.surface2)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text(language == .japanese ? L("일본어") : L("영어"))
                    .font(QNFont.body(12.5).weight(.medium))
                    .foregroundStyle(QNColor.text)
                Text(language == .japanese ? L("note.com · 발음과 뜻") : L("Guardian · BBC · NPR · 핵심 단어와 뜻"))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer()
            if enabled, !selected {
                Button(L("이 언어로 보기")) {
                    model.setSelectedLanguage(language)
                }
                .buttonStyle(QNSecondaryButtonStyle())
            } else if selected {
                QNPill(text: L("지금 보는 중"), color: QNColor.accent)
            }
            Toggle("", isOn: Binding(
                get: { enabled },
                set: { model.setLanguageEnabled(language, enabled: $0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
            .disabled(enabled && model.availableLanguages.count <= 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.45))
        )
    }

    // MARK: - Categories

    private var categoriesPage: some View {
        let language = model.settings.selectedLanguage
        let selected = model.settings.categories(for: language)
        return VStack(alignment: .leading, spacing: 14) {
            card(title: L("관심사"), detail: L("%d개 선택", selected.count)) {
                if model.availableLanguages.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(model.availableLanguages, id: \.self) { item in
                            let isOn = item == language
                            Button {
                                model.setSelectedLanguage(item)
                            } label: {
                                Text(item == .japanese ? "日本語" : "English")
                                    .font(QNFont.caption(11.5).weight(isOn ? .semibold : .regular))
                                    .foregroundStyle(isOn ? QNColor.text : QNColor.muted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                                            .fill(isOn ? QNColor.surface3 : QNColor.surface2.opacity(0.5))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                    .padding(.bottom, 8)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 210), spacing: 8)], spacing: 8) {
                    ForEach(CategoryCatalog.items(for: language)) { item in
                        categoryToggle(item, language: language)
                    }
                }
                Text(L("카테고리를 바꾸면 그 주제의 새 글만 확인해요. 이미 모은 글은 그대로 남아요."))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                    .padding(.top, 9)
            }

            card(title: L("직접 추가"), detail: L("크리에이터 · 매거진 · 해시태그 · 개별 글")) {
                HStack(spacing: 8) {
                    Button {
                        model.showingAddSource = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 9, weight: .semibold))
                            Text(L("소스 추가"))
                        }
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                    Spacer()
                    Text(L("소스 탭에서 관리할 수 있어요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                }
            }
        }
    }

    private func categoryToggle(_ item: CategoryCatalog.Item, language: ContentLanguage) -> some View {
        let isOn = model.settings.categories(for: language).contains(item.japanese)
        return Button {
            model.toggleCategory(item.japanese, language: language)
        } label: {
            HStack(spacing: 9) {
                Text(item.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isOn ? QNColor.accentInk : QNColor.muted)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isOn ? QNColor.accent : QNColor.surface2)
                    )
                VStack(alignment: .leading, spacing: 0) {
                    Text(language == .japanese ? item.japanese : item.english)
                        .font(QNFont.jp(12.5, weight: .medium))
                        .foregroundStyle(QNColor.text)
                    Text(L(item.korean))
                        .font(QNFont.caption(9.5))
                        .foregroundStyle(QNColor.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 12))
                    .foregroundStyle(isOn ? QNColor.accent : QNColor.faint)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                    .fill(isOn ? QNColor.accent.opacity(0.06) : QNColor.surface2.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                    .strokeBorder(isOn ? QNColor.accent.opacity(0.35) : QNColor.line, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: QN.rMD, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOn ? L("선택됨") : L("선택 안 됨"))
    }

    // MARK: - Reading

    private var readingPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("3줄 표시"), detail: L("읽는 언어에 맞춰")) {
                VStack(alignment: .leading, spacing: 6) {
                    toggleRow(L("후리가나"), detail: L("한자 위에 히라가나 읽기를 작게"), isOn: binding(\.showFurigana))
                    toggleRow(L("한국어 발음"), detail: L("쿄-토데, 히토리타비처럼 한글로 읽는 법"), isOn: binding(\.showPronunciation))
                    toggleRow(L("영어 핵심 단어"), detail: L("문장당 최대 3개 단어의 뜻을 함께 보여줘요"), isOn: binding(\.showGlossary))
                    toggleRow(L("뜻"), detail: L("자연스러운 한국어로 한 줄"), isOn: binding(\.showMeaning))
                }
                HStack(spacing: 6) {
                    Text("京都で、ひとり旅")
                    Text("/")
                        .foregroundStyle(QNColor.faint)
                    Text("쿄-토데, 히토리타비")
                        .foregroundStyle(QNColor.jade)
                    Text("/")
                        .foregroundStyle(QNColor.faint)
                    Text("교토에서, 혼자 여행")
                        .foregroundStyle(QNColor.muted)
                }
                .font(QNFont.caption(11.5))
                .foregroundStyle(QNColor.textSoft)
                .padding(.top, 10)

                Text(L("발음은 기계 번역이 아니라 가나 → 한글 대응표로 만들어요. 장음은 -, 촉음은 받침으로 표기합니다."))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
                    .padding(.top, 5)
            }

            card(title: L("읽어주기"), detail: L("나타날 때 자동으로 1회")) {
                VStack(alignment: .leading, spacing: 10) {
                    toggleRow(L("자동 읽기"), detail: L("조용한 시간·집중 모드에서는 자동으로 꺼요"), isOn: binding(\.autoSpeak))

                    labeledRow(L("엔진"), detail: engineDetail) {
                        Picker("", selection: binding(\.ttsEngine)) {
                            Text(L("자동")).tag(TTSEngine.automatic)
                            Text("Edge").tag(TTSEngine.edge)
                            Text("Apple").tag(TTSEngine.apple)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: controlWidth)
                    }

                    if model.settings.ttsEngine != .apple {
                        edgeStatusRow
                        labeledRow(L("일본어 목소리"), detail: L("Edge 온라인 음성")) {
                            Picker("", selection: binding(\.edgeJapaneseVoice)) {
                                ForEach(EdgeTTS.voices(for: .japanese)) { voice in
                                    Text(voice.displayName).tag(voice.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: controlWidth)
                        }
                        labeledRow(L("영어 목소리"), detail: L("Edge 온라인 음성")) {
                            Picker("", selection: binding(\.edgeEnglishVoice)) {
                                ForEach(EdgeTTS.voices(for: .english)) { voice in
                                    Text(voice.displayName).tag(voice.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: controlWidth)
                        }
                        labeledRow(L("Edge 속도"), detail: L("MP3로 캐시해 다시 쓰지 않아요")) {
                            Picker("", selection: binding(\.edgeRate)) {
                                Text("0.8×").tag(0.8)
                                Text("1.0×").tag(1.0)
                                Text("1.2×").tag(1.2)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: controlWidth)
                        }
                    }

                    if model.settings.ttsEngine != .edge {
                        labeledRow(L("Apple 목소리"), detail: appleVoiceSubtitle) {
                            Picker("", selection: appleVoiceBinding) {
                                ForEach(model.speech.availableVoices(for: model.settings.selectedLanguage)) { voice in
                                    Text(voice.name).tag(voice.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: controlWidth)
                        }

                        labeledRow(L("Apple 속도"), detail: L("처음에는 조금 느리게")) {
                            Picker("", selection: binding(\.speechRate)) {
                                Text("0.7×").tag(0.7)
                                Text("0.85×").tag(0.85)
                                Text("1.0×").tag(1.0)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: controlWidth)
                        }
                    }

                    HStack(spacing: 8) {
                        Button {
                            model.speech.speakText(
                                "京都の朝は、少し静かでした。",
                                configuration: model.speechConfiguration(for: .japanese)
                            )
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 9))
                                Text(L("일본어 미리 듣기"))
                            }
                        }
                        .buttonStyle(QNSecondaryButtonStyle())

                        Button {
                            model.speech.speakText(
                                "The coastal walk is quiet in autumn.",
                                configuration: model.speechConfiguration(for: .english)
                            )
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 9))
                                Text(L("영어 미리 듣기"))
                            }
                        }
                        .buttonStyle(QNSecondaryButtonStyle())

                        if !model.translationAvailable {
                            Text(L("번역 언어팩이 없어 뜻 준비 중으로 표시돼요."))
                                .font(QNFont.caption(10))
                                .foregroundStyle(QNColor.gold)
                        }
                        Spacer()
                    }

                    if model.settings.ttsEngine != .apple {
                        Divider().overlay(QNColor.line)
                        HStack(spacing: 7) {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 10))
                                .foregroundStyle(QNColor.muted)
                            Text(L("음성 캐시"))
                                .font(QNFont.caption(11))
                                .foregroundStyle(QNColor.textSoft)
                            Text(L("%d개 · %.1fMB", edgeCache.fileCount, edgeCache.megabytes))
                                .font(QNFont.caption(10.5))
                                .foregroundStyle(QNColor.faint)
                            Spacer()
                            Button(L("캐시 비우기")) {
                                let ok = EdgeTTSCache.clear()
                                edgeCache = EdgeTTSCache.info()
                                model.showToast(
                                    ok ? L("음성 캐시를 비웠어요") : L("캐시를 비우지 못했어요"),
                                    detail: L("다음 재생 때 다시 합성해요.")
                                )
                            }
                            .buttonStyle(QNSecondaryButtonStyle())
                            .disabled(edgeCache.isEmpty)
                        }
                        Text(L("Edge TTS는 문장을 Microsoft 서버로 보내 합성하고, 한 번 받은 음성은 이 Mac에 캐시해요."))
                            .font(QNFont.caption(10))
                            .foregroundStyle(QNColor.faint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var retranslateTitle: String {
        guard let language = retranslateLanguage else { return L("전체 다시 번역할까요?") }
        return language == .japanese ? L("일본어를 다시 번역할까요?") : L("영어를 다시 번역할까요?")
    }

    private func providerRow(_ provider: TranslationProvider) -> some View {
        HStack(spacing: 9) {
            Image(systemName: provider.type.symbolName)
                .font(.system(size: 11))
                .foregroundStyle(QNColor.muted)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(provider.name)
                        .font(QNFont.body(12.5).weight(.medium))
                        .foregroundStyle(QNColor.text)
                    if !provider.enabled {
                        Text(L("꺼짐"))
                            .font(QNFont.caption(9))
                            .foregroundStyle(QNColor.faint)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(QNColor.surface3))
                    }
                }
                Text(providerSubtitle(provider))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)

            if provider.type != .appleFM {
                Toggle("", isOn: Binding(
                    get: { provider.enabled },
                    set: { enabled in
                        var updated = provider
                        updated.enabled = enabled
                        model.updateProvider(updated)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)

                Button {
                    editingProvider = provider
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11))
                        .foregroundStyle(QNColor.muted)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L("프로바이더 편집"))
            } else {
                Text(L("온디바이스"))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.jade)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.45))
        )
    }

    private func providerSubtitle(_ provider: TranslationProvider) -> String {
        switch provider.type {
        case .appleFM:
            return L("온디바이스 · 무료 · 오프라인")
        case .ollama:
            let model = provider.model.isEmpty ? L("모델 미지정") : provider.model
            return "\(provider.baseURL) · \(model)"
        case .openAICompatible:
            let model = provider.model.isEmpty ? L("모델 미지정") : provider.model
            return "\(provider.baseURL) · \(model)"
        }
    }

    private var engineDetail: String {
        switch model.settings.ttsEngine {
        case .automatic:
            return EdgeTTS.isInstalled ? L("Edge가 있으면 Edge, 없으면 Apple") : L("edge-tts가 없어 Apple 음성")
        case .edge:
            return EdgeTTS.isInstalled ? L("온라인 신경망 음성") : L("edge-tts 설치가 필요해요")
        case .apple:
            return L("오프라인 시스템 음성")
        }
    }

    @ViewBuilder
    private var edgeStatusRow: some View {
        HStack(spacing: 6) {
            Image(systemName: EdgeTTS.isInstalled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(EdgeTTS.isInstalled ? QNColor.jade : QNColor.gold)
            if let binary = EdgeTTS.binaryPath() {
                Text(L("edge-tts 준비됨 · %@", binary.path))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
                    .lineLimit(1)
            } else {
                Text(L("edge-tts가 없어 Apple 음성으로 넘어가요. `pipx install edge-tts`로 설치할 수 있어요."))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.gold)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 2)
    }

    private var appleVoiceSubtitle: String {
        let language = model.settings.selectedLanguage
        if model.settings.voiceIdentifier(for: language) == nil {
            return language == .japanese ? L("시스템의 일본어 음성 · 기본") : L("시스템의 영어 음성 · 기본")
        }
        return language == .japanese ? L("시스템의 일본어 음성") : L("시스템의 영어 음성")
    }

    private var appleVoiceBinding: Binding<String> {
        let language = model.settings.selectedLanguage
        return Binding(
            get: {
                model.settings.voiceIdentifier(for: language)
                    ?? model.speech.availableVoices(for: language).first?.id
                    ?? ""
            },
            set: { value in
                model.updateSettings { $0.setVoiceIdentifier(value.isEmpty ? nil : value, for: language) }
            }
        )
    }

    // MARK: - Collection

    private var collectionPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("새 글 확인"), detail: L("제목과 본문을 저장해 오프라인에서도 읽어요")) {
                VStack(alignment: .leading, spacing: 10) {
                    labeledRow(L("확인 간격"), detail: L("한 번에 하나의 큐로, 1.5초 간격")) {
                        Picker("", selection: binding(\.collectIntervalMinutes)) {
                            Text(L("30분마다")).tag(30)
                            Text(L("1시간마다")).tag(60)
                            Text(L("6시간마다")).tag(360)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: controlWidth)
                    }

                    HStack(spacing: 8) {
                        Button(model.isCollecting ? L("모으는 중…") : L("지금 확인")) {
                            model.refreshNow()
                        }
                        .buttonStyle(QNPrimaryButtonStyle())
                        .disabled(model.isCollecting)

                        Text(L("마지막 수집 %@", model.lastCollectedAt.map { QNFormat.age($0) } ?? L("없음")))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                        Spacer()
                    }
                }
            }

            card(title: L("보관"), detail: L("읽지 않아도 글을 삭제하지 않아요")) {
                VStack(alignment: .leading, spacing: 8) {
                    infoRow(L("모은 글"), value: L("%d편", model.data.articles.count))
                    infoRow(L("본문 캐시"), value: cacheSizeText)
                    infoRow(L("번역 캐시"), value: L("%d개", model.data.translations.count))
                    Text(L("오래된 본문 캐시만 정리하고, 모은 글과 글자 기록은 그대로 둬요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Button(L("본문 캐시만 비우기")) {
                        model.clearBodyCache()
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                    .padding(.top, 2)
                }
            }

            card(title: L("수집 정책"), detail: L("note.com 공개 콘텐츠")) {
                VStack(alignment: .leading, spacing: 5) {
                    bullet(L("공식 RSS(크리에이터·매거진·해시태그)와 공개 기사 HTML만 사용해요."))
                    bullet(L("/api/*와 /search는 robots.txt에서 disallow라 호출하지 않아요."))
                    bullet(L("요청은 단일 큐, 최소 1.5초 간격, 캐시·백오프를 지켜요."))
                    bullet(L("유료·멤버십 글은 미리보기만 저장해요."))
                    bullet(L("본문은 개인 열람용으로만 캐시하고, 원문 링크와 작성자를 표시해요."))
                }
            }
        }
    }

    // MARK: - Sources

    private var sourcesPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            card(title: L("소스"), detail: L("%d개", model.data.sources.count)) {
                HStack {
                    Text(L("끄면 새 글을 확인하지 않아요. 모은 글은 그대로 남아요."))
                        .font(QNFont.caption(10.5))
                        .foregroundStyle(QNColor.faint)
                    Spacer()
                    Button {
                        model.showingAddSource = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 9, weight: .semibold))
                            Text(L("소스 추가"))
                        }
                    }
                    .buttonStyle(QNSecondaryButtonStyle())
                }
                .padding(.bottom, 4)

                VStack(spacing: 6) {
                    ForEach(ContentLanguage.allCases, id: \.self) { language in
                        let group = model.data.sources.filter { $0.language == language }
                        if !group.isEmpty {
                            HStack {
                                Text(language == .japanese ? "日本語" : "English")
                                    .font(QNFont.caption(10).weight(.semibold))
                                    .foregroundStyle(QNColor.faint)
                                    .textCase(.uppercase)
                                    .tracking(0.5)
                                Spacer()
                            }
                            .padding(.top, 6)
                            ForEach(group) { source in
                                sourceRow(source)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sourceRow(_ source: Source) -> some View {
        HStack(spacing: 10) {
            Image(systemName: source.kind == .article ? "doc.text" : "dot.radiowaves.left.and.right")
                .font(.system(size: 10))
                .foregroundStyle(source.isEnabled ? QNColor.jade : QNColor.faint)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(QNColor.surface2)
                )
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(source.title)
                        .font(QNFont.body(12).weight(.medium))
                        .foregroundStyle(QNColor.text)
                        .lineLimit(1)
                    QNPill(text: CategoryCatalog.label(source.category, language: source.language), color: QNColor.muted)
                }
                Text(model.sourceSubtitle(source))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
                    .lineLimit(1)
            }
            Spacer()
            if let last = source.lastFetchedAt {
                Text(QNFormat.age(last))
                    .font(QNFont.caption(9.5))
                    .foregroundStyle(QNColor.faint)
            }
            Toggle("", isOn: Binding(
                get: { source.isEnabled },
                set: { _ in model.toggleSource(source) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)

            Button {
                model.removeSource(source)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 9))
                    .foregroundStyle(QNColor.muted)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help(L("소스 삭제"))
            .accessibilityLabel(L("소스 삭제"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .fill(QNColor.surface2.opacity(0.45))
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                .strokeBorder(QNColor.line.opacity(0.7), lineWidth: 1)
        )
    }

    // MARK: - Components

    private func card<Content: View>(
        title: String,
        detail: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(title)
                    .font(QNFont.body(13).weight(.semibold))
                    .foregroundStyle(QNColor.text)
                Text(detail)
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
                Spacer()
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .fill(QNColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .strokeBorder(QNColor.line, lineWidth: 1)
        )
    }

    private func labeledRow<Content: View>(
        _ title: String,
        detail: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(QNFont.body(12).weight(.medium))
                    .foregroundStyle(QNColor.text)
                Text(detail)
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer(minLength: 8)
            content()
        }
    }

    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(QNFont.body(12).weight(.medium))
                    .foregroundStyle(QNColor.text)
                Text(detail)
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
        .padding(.vertical, 4)
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.muted)
            Spacer()
            Text(value)
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.textSoft)
                .lineLimit(1)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Circle()
                .fill(QNColor.faint)
                .frame(width: 3, height: 3)
                .padding(.top, 5)
            Text(text)
                .font(QNFont.caption(10.5))
                .foregroundStyle(QNColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }

    private func binding<T>(_ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { model.settings[keyPath: keyPath] },
            set: { value in model.updateSettings { $0[keyPath: keyPath] = value } }
        )
    }
}
