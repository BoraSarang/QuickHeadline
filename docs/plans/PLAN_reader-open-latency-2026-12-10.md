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

## [NEXT]
1. 계측 커밋을 PR #7에 포함해 머지하고 설치본을 교체한다.
2. 사용자가 글을 열 때 DebugPanel의 `[PERF] [READER]` 두 줄(onAppear/첫 런루프)을 알려 주면 그 수치로 병목 구간을 확정한다.
3. onAppear가 느리면 `readerStats`/rightRail 계산을 캐시로 옮기고, 빠르면 첫 레이아웃(카드 수·그림자·텍스트) 쪽을 줄인다.
