# PLAN — 본문 진입 1초+ 지연 계측·개선 (2026-12-10)

## 이번 변경 (1줄)
`AppModel.open`~`ReaderView.onAppear`/다음 런루프 구간에 `DebugLogger.perf` 계측을 넣어, 지연이 클릭→모델 준비인지 첫 레이아웃인지 구분한다.

## 영향 (3줄)
- 참조 지점: `App/AppModel.swift` `open(articleID:)`·`noteReaderAppeared`, `App/Views/ReaderView.swift` `.onAppear`/`.onChange(of: live.id)`, `App/Views/RootView.swift` 리더 전환(0.2s 페이드).
- 정본: 진단·다음 조치는 이 파일, 로그 UI는 `App/Views/DebugPanelView.swift`(in-memory `DebugLogStore`).
- 예외: 사용자 실기 판정 전에는 원인 단정 금지. 본문 진입 지연 수치는 사용자 재현 로그로만 확정한다.

## 가설
1. 클릭→`open` 자체는 가볍다(`recordOpen` + `scheduleSave` 디바운스). 지연은 리더 첫 body 계산/레이아웃일 가능성이 크다.
2. `readerStats`가 매 body마다 전체 본문을 join한다(영어는 `uniqueCharacters`가 조기 반환되지만 newlyMet용 join은 수행).
3. `rightRail`/`readingSummary`가 매 body마다 전체 글 목록을 훑으면 첫 프레임이 느려질 수 있다.

## 탐색 중 확인된 새 가설 (2026-12-10)

- `ReaderView.onAppear` → `prepareBodyTranslation` → `bodyTranslationPending(for:)`가
  영어 글에서 **문장마다 `NLTagger`를 새로 만들어** glossary 후보를 뽑는다
  (`GlossaryBuilder.candidates`, 본문 30문장이면 30회+).
- 사용자는 영어 발음(가운데 줄=glossary)을 보려면 `englishDisplay.showGlossary`를
  켜 둔 상태이므로, 영어 글을 열 때마다 이 경로가 메인 스레드에서 실행된다.
- `GlossaryBuilder.requests`도 문장마다 NLTagger를 만들어 번역 Task 안에서
  메인 액터를 점유한다. 즉 "1초 지연"은 첫 레이아웃이 아니라 onAppear 동기 작업일 가능성이 높다.

## [NEXT]
1. 계측 커밋을 PR #7에 포함해 머지하고 설치본을 교체한다. (완료: main 3871b4c)
2. `bodyTranslationPending`의 NLTagger 검사를 글 열기 경로에서 분리한다. (완료, 이번 변경)
   - 빠른 가드(제목/문장 뜻이 비었는지) 먼저 → 무거운 glossary 검사는 `Task.detached`로.
   - 후보 집합은 글당 한 번만 계산해 `articleGlossaryTerms`에 캐시하고 `TranslationCache.hasMissingGlossary`로 판정.
   - `isArticleTranslationFailed`도 같은 캐시를 사용해 body마다 NLTagger를 돌리지 않게 한다.
3. 사용자가 글을 열 때 DebugPanel의 `[PERF] [READER]` 두 줄(onAppear/첫 런루프)을 알려 주면 수치로 확정한다.
4. 그래도 느리면 `readerStats`/rightRail 계산을 캐시로 옮기고, 빠르면 첫 레이아웃 쪽을 줄인다.
5. 배포용은 Debug 대신 Release 빌드 설치도 검토한다(디버그 SwiftUI 레이아웃 오버헤드).
