import SwiftUI
import QuickHeadlineCore

/// Adds or edits one translation provider. API keys are written to
/// `SecretStore` (0600 file), never to the provider settings themselves.
struct ProviderEditorSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let original: TranslationProvider
    let isNew: Bool

    @State private var draft: TranslationProvider
    @State private var apiKeyInput = ""
    @State private var hasStoredKey = false
    @State private var models: [String] = []
    @State private var loadingModels = false
    @State private var statusMessage: String?
    @State private var statusOK = false
    @State private var testing = false
    @State private var testLanguage: ContentLanguage = .japanese
    @State private var confirmingDelete = false

    init(provider: TranslationProvider, isNew: Bool) {
        self.original = provider
        self.isNew = isNew
        _draft = State(initialValue: provider)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(QNColor.line).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    connectionCard
                    if draft.type.needsAPIKey {
                        keyCard
                    }
                    actionsCard
                }
                .padding(20)
            }
            Rectangle().fill(QNColor.line).frame(height: 1)
            footer
        }
        .frame(width: 520, height: 560)
        .background(QNColor.bg)
        .onAppear {
            hasStoredKey = !draft.secretID.isEmpty && SecretStore.has(account: draft.secretID)
        }
        .alert(L("프로바이더를 삭제할까요?"), isPresented: $confirmingDelete) {
            Button(L("취소"), role: .cancel) {}
            Button(L("삭제"), role: .destructive) {
                model.removeProvider(id: draft.id)
                dismiss()
            }
        } message: {
            Text(L("저장한 API 키도 함께 지워요. 다른 프로바이더에는 영향이 없어요."))
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: draft.type.symbolName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(draft.type == .appleFM ? QNColor.accent : QNColor.jade)
            VStack(alignment: .leading, spacing: 1) {
                Text(isNew ? L("프로바이더 추가") : L("프로바이더 편집"))
                    .font(QNFont.title(16))
                    .foregroundStyle(QNColor.text)
                Text(draft.type.displayTitle)
                    .font(QNFont.caption(11))
                    .foregroundStyle(QNColor.faint)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: - Connection

    private var connectionCard: some View {
        card(title: L("연결")) {
            VStack(alignment: .leading, spacing: 12) {
                field(L("이름")) {
                    TextField("", text: $draft.name)
                        .textFieldStyle(.roundedBorder)
                }

                if draft.type.isWebEngine {
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(QNColor.accent)
                            .padding(.top, 1)
                        Text(L("API 키 없이 동작하는 비공식 웹 번역이에요. 번역할 문단이 외부 서비스로 전송되고, 서비스 사정에 따라 언제든 막힐 수 있어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: QN.rMD, style: .continuous)
                            .fill(QNColor.surface2.opacity(0.6))
                    )
                }

                if draft.type.needsBaseURL {
                    field(L("주소 (Base URL)")) {
                        VStack(alignment: .leading, spacing: 4) {
                            TextField(draft.type == .ollama ? "http://localhost:11434" : "https://api.openai.com/v1",
                                      text: $draft.baseURL)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12.5, design: .monospaced))
                            Text(draft.type == .ollama
                                 ? L("Ollama 기본 주소는 http://localhost:11434 예요.")
                                 : L("/v1까지 포함해 입력하거나 /chat/completions 전체 주소를 넣어도 돼요."))
                                .font(QNFont.caption(10.5))
                                .foregroundStyle(QNColor.faint)
                        }
                    }

                    field(L("모델")) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                TextField(draft.type == .ollama ? "qwen2.5" : "gpt-4.1-mini",
                                          text: $draft.model)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 12.5, design: .monospaced))
                                Button(L("불러오기")) { loadModels() }
                                    .buttonStyle(QNSecondaryButtonStyle())
                                    .disabled(loadingModels)
                            }
                            if loadingModels {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text(L("모델 목록을 불러오는 중"))
                                        .font(QNFont.caption(10.5))
                                        .foregroundStyle(QNColor.faint)
                                }
                            } else if !models.isEmpty {
                                Menu {
                                    ForEach(models, id: \.self) { name in
                                        Button(name) { draft.model = name }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "list.bullet")
                                        Text(L("%d개 모델", models.count))
                                    }
                                    .font(QNFont.caption(11))
                                    .foregroundStyle(QNColor.jade)
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize()
                            }
                        }
                    }
                }

                Toggle(L("사용"), isOn: $draft.enabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(QNFont.body(12.5))
                    .foregroundStyle(QNColor.textSoft)
            }
        }
    }

    // MARK: - API key

    private var keyCard: some View {
        card(title: L("API 키")) {
            VStack(alignment: .leading, spacing: 6) {
                SecureField(hasStoredKey ? L("저장된 키 · 바꾸려면 새 값을 입력") : "sk-...", text: $apiKeyInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5, design: .monospaced))
                HStack(spacing: 6) {
                    if hasStoredKey {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(QNColor.jade)
                        Text(L("이 Mac에 저장된 키가 있어요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.jade)
                    } else {
                        Text(L("키는 ~/Library/Application Support/QuickHeadline/secrets.json 에 0600 권한으로 저장해요."))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNColor.faint)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private var actionsCard: some View {
        card(title: L("확인")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Button(L("연결 테스트")) { testConnection() }
                        .buttonStyle(QNSecondaryButtonStyle())
                        .disabled(testing || !isValid)
                    Picker("", selection: $testLanguage) {
                        Text("日本語").tag(ContentLanguage.japanese)
                        Text("English").tag(ContentLanguage.english)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                    if testing {
                        ProgressView().controlSize(.small)
                    }
                    if let statusMessage {
                        Text(statusMessage)
                            .font(QNFont.caption(11))
                            .foregroundStyle(statusOK ? QNColor.jade : QNColor.danger)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                Text(L("짧은 문장을 보내 뜻이 돌아오는지 확인해요. 결과는 저장하지 않아요."))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)

                if !isNew {
                    Divider().overlay(QNColor.line)
                    Button(L("이 프로바이더 삭제")) { confirmingDelete = true }
                        .buttonStyle(.plain)
                        .font(QNFont.caption(11.5).weight(.medium))
                        .foregroundStyle(QNColor.danger)
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Spacer()
            Button(L("취소")) { dismiss() }
                .buttonStyle(QNSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
            Button(isNew ? L("추가") : L("저장")) { save() }
                .buttonStyle(QNPrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(!isValid)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: - Helpers

    private var isValid: Bool {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard draft.type != .appleFM else { return true }
        return draft.isConfigured
    }

    private func save() {
        if !apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            model.saveAPIKey(apiKeyInput, for: draft)
        }
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.baseURL = TranslationEndpoint.normalized(draft.baseURL)
        draft.model = draft.model.trimmingCharacters(in: .whitespacesAndNewlines)
        if isNew {
            model.addProvider(draft)
        } else {
            model.updateProvider(draft)
        }
        dismiss()
    }

    private func persistKeyIfNeeded() {
        let key = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        if model.saveAPIKey(key, for: draft) {
            apiKeyInput = ""
            hasStoredKey = true
        }
    }

    private func loadModels() {
        persistKeyIfNeeded()
        loadingModels = true
        statusMessage = nil
        Task {
            let result = await model.fetchModels(for: draft)
            loadingModels = false
            switch result {
            case .success(let names):
                models = names
                if draft.model.isEmpty, let first = names.first {
                    draft.model = first
                }
                statusOK = true
                statusMessage = L("%d개 모델을 찾았어요.", names.count)
            case .failure(let error):
                statusOK = false
                statusMessage = error.localizedDescription
            }
        }
    }

    private func testConnection() {
        persistKeyIfNeeded()
        testing = true
        statusMessage = nil
        Task {
            let result = await model.testProvider(draft, language: testLanguage)
            testing = false
            switch result {
            case .success(let seconds):
                statusOK = true
                statusMessage = String(format: L("연결됨 · %.1f초"), seconds)
            case .failure(let error):
                statusOK = false
                statusMessage = error.localizedDescription
            }
        }
    }

    private func card<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(QNFont.body(12.5).weight(.semibold))
                .foregroundStyle(QNColor.text)
            content()
        }
        .padding(14)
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

    private func field<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(QNFont.caption(11))
                .foregroundStyle(QNColor.muted)
            content()
        }
    }
}

// MARK: - Provider type presentation

extension TranslationProviderType {
    var displayTitle: String {
        switch self {
        case .appleFM: return L("Apple Translation · 온디바이스")
        case .ollama: return L("Ollama · 로컬")
        case .openAICompatible: return L("OpenAI 호환 · 원격")
        case .googleWeb: return L("구글 웹 번역 · 비공식")
        case .edgeWeb: return L("엣지 웹 번역 · 비공식")
        case .papagoWeb: return L("파파고 · 비공식")
        }
    }

    var symbolName: String {
        switch self {
        case .appleFM: return "apple.logo"
        case .ollama: return "desktopcomputer"
        case .openAICompatible: return "network"
        case .googleWeb: return "globe"
        case .edgeWeb: return "globe"
        case .papagoWeb: return "globe"
        }
    }
}
