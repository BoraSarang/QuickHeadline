# PLAN — 본문 번역 실패 표시·재시도 (2026-12-10)

## 변경 1줄
본문 번역이 실패해도 "뜻 준비 중"으로 고착되던 상태를, 실패 표시 + "다시 시도" 버튼으로 바꾼다.

## 영향 3줄
- 참조 지점: `App/AppModel.swift` `prepareBodyTranslation`(1748)·`performArticleTranslation`(1770)·`translateArticleBody`(1667), `App/Views/ReaderView.swift` `helpPreparing`(409)·제목 `meaningPendingLabel`(399).
- 정본 위치: 실패 계측은 `App/Services/TranslationUsage.swift`, 오류 코드 매핑은 `QuickHeadlineCore/.../TranslationProviders.swift` (`E-MACOS-MODEL-0502`).
- 예외 조항: 새 UI는 macOS 26 SwiftUI 기본 컨트롤만 사용, 앱 스토어 배포 금지·main 직접 push 금지 유지(PR 경유).

## 진단
- `translateTexts`/`translateGlossaryItems`는 실패 시 빈 딕셔너리를 반환하고 오류를 삼킨다.
- `performArticleTranslation`은 결과와 무관하게 완료 로그만 남기므로, 리더는 `preparingArticleIDs` 해제 후에도 `titleMeaning.isEmpty`/`meaning.isEmpty`라 계속 "뜻 준비 중"을 표시한다.
- 재시도 경로: `prepareBodyTranslation`은 `preparingArticleIDs.insert`에 성공해야 시작하므로 버튼에서 다시 호출하면 된다. 단 실패 상태를 지우고 호출해야 한다.

## [NEXT]
1. `AppModel`에 `failedArticleTranslations: Set<UUID>` + `markArticleTranslationFailed/Clear` 추가.
2. `performArticleTranslation` 완료 후 `bodyTranslationPending`이면 실패로 마킹(성공 시 해제).
3. `ReaderView` 제목 라벨/도움 배너: 실패 시 "번역 실패" + "다시 시도" 버튼(`prepareBodyTranslation`) 노출.
