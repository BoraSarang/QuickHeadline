# PLAN — 웹 번역 엔진(구글·엣지·파파고) 추가

> 상태: 구현·실기 확인 완료 · 0.2.0 릴리스(2026-12-07) · 브랜치 `fix/kana-reader-ui`

## 변경 1줄
번역 공급자에 **웹 엔진 3종(구글·엣지·파파고)** 을 추가해, API 키·모델 없이 설정에서 고를 수 있게 한다. (ZenChat-09 `WebTranslateClient.swift` 이식)

## 영향 3줄
- **참조 지점**: `TranslationProviderType`/`TranslationProviderClient`(Core), `ProviderEditorSheet`·`SettingsScreen`(설정 UI), `TranslationUsage`(사용량 표시), `AppModel`(기본 공급자 저장).
- **정본 위치**: 엔진 요청·파싱은 `QuickHeadlineCore/Sources/QuickHeadlineCore/WebTranslateClient.swift`, 타입·설정은 `TranslationProviders.swift`.
- **예외 조항**: 웹 엔진은 **비공식 엔드포인트**라 예고 없이 깨질 수 있다. 키·모델·baseURL이 필요 없고, 번역 대상 문단 텍스트가 외부 서비스로 전송됨을 설정 UI에 명시한다. `data.json` 스키마·번역 파이프라인은 변경하지 않는다(기존 `TranslationProvider` 배열에 타입만 추가).

## 설계
1. `TranslationProviderType`에 `googleWeb`, `edgeWeb`, `papagoWeb` 추가.
   - `needsBaseURL = false`, `needsModel = false`, `needsAPIKey = false`.
2. `TranslationEndpoint`는 웹 타입이면 `nil`을 돌려주고(기존 게이트), 클라이언트가 `WebTranslateClient`로 분기한다.
3. `WebTranslateClient`(Core, Foundation만):
   - `Engine` enum(타입에서 직접 매핑, 별도 modelID 형식 없음).
   - 구글: `POST translate.googleapis.com/translate_a/t?client=gtx&sl=auto&tl=ko`, `q` 반복 폼.
   - 엣지: `POST edge.microsoft.com/translate/translatetext?from=&to=ko&isEnterpriseClient=false`, JSON 문자열 배열.
   - 파파고: `POST papago.naver.com/api/text/translation`, 폼 1건, `\n\n` 경계 분할·실패 시 순차 재요청.
   - 청킹(40문단/4,000자)·엔진별 병렬(구글·엣지 2, 파파고 1). 429/403은 `TranslationProviderError.http`로 올려 호출부가 Apple 폴백을 타게 한다.
   - 이미 한국어(`srcLangType == "ko"`) 문단은 원문 유지.
4. `TranslationProviderClient.translate(...)`가 웹 타입이면 `WebTranslateClient` 경유, 아니면 기존 OpenAI 호환 경로.
   - 웹 엔진은 프롬프트가 없으므로 `systemPrompt`·`responseText` 경로를 타지 않는다.
5. 설정 UI:
   - `ProviderEditorSheet`: 타입 선택에 3종 추가, 웹 엔진 선택 시 baseURL·모델·API 키 필드를 숨기고 "비공식 웹 번역 · 문단이 외부로 전송됨" 안내.
   - `SettingsScreen`: 공급자 목록에 타입 라벨 표시, 모델 테스트(`fetchModels`)는 웹 엔진에서 비활성/생략.
6. i18n: `Scripts/make-strings.py`에 라벨·안내 문구 en/ko 추가.

## 테스트
- `WebTranslateClientTests` (11개, 0실패): 웹 타입 `needs*`·`isConfigured`·엔드포인트 nil, `webEngine` 매핑, `newProvider` 이름 중복, 구글/엣지 파서(정상·스칼라·개수 불일치·빈 값 skip), `splitParagraphs`, `merged`, 웹 공급자 glossary 거부.
- 기존 `swift test --package-path QuickHeadlineCore` 전체 통과 유지.

## 검증
- `./Scripts/build.sh Debug` / `Release` 성공, Release 번들에 Core 리소스 포함.
- `~/Applications/QuickHeadline.app` 덮어쓰기 설치는 실기 확인 단계에서.
- 실기 확인(사용자): 설정 → 번역 공급자 → 구글/엣지/파파고 선택 → 일본어 글 번역 → 한국어 결과·이미 한국어인 문단 유지 확인.

## 리스크
- 비공식 엔드포인트 변경·차단(429/403) 가능 → 오류 시 기존 공급자로 폴백 안내.
- 파파고는 긴 글에서 문단 경계가 합쳐질 수 있어 순차 재요청 안전망을 둔다.
- 외부 전송 고지 없이 기본값으로 두지 않는다(기본 공급자는 기존 Apple FM 유지).
