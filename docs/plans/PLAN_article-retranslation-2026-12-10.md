# PLAN — 리더에서 프로바이더·모델을 골라 다시 번역 (2026-12-10)

## 이번 변경 (1줄)
리더의 도움 영역에 `다시 번역` 버튼을 두고, 프로바이더·모델을 고르면 그 글의 제목·문장·glossary 캐시를 비우고 선택한 조합으로 즉시 다시 번역해 같은 캐시에 덮어쓴다.

## 영향 (3줄)
- 참조 지점: `App/Views/ReaderView.swift` 도움/제목 영역, `App/AppModel.swift` `translateArticleOnDemand`·`translateArticleBody`·`translateTexts`(프로바이더 override), `QuickHeadlineCore/.../TranslationProviders.swift`(기존 Route/모델 목록), `SettingsScreen`의 모델 로드 로직.
- 정본: 이 파일(동작·캐시 무효화 규칙), 사용자 안내는 `docs/PRODUCT.md`·`README`에 필요 시 1줄, bd `qn-cgx` 후속(새 이슈).
- 예외: 선택한 조합은 이번 재번역에만 적용하고 전역 언어 경로는 바꾸지 않는다(사용자가 설정을 바꾼 줄 알게 되는 부작용 방지). 실기 화면 판정은 사용자 몫.

## "뜻 준비 중"으로 바뀌는 이유 (진단)
- 제목 뜻은 `titleMeaning` 필드이고, 제목 번역 캐시가 없거나 `applyingTranslations`가 `""`로 되돌리면 다시 `뜻 준비 중`이 된다.
- 리더는 열릴 때 `prepareBodyTranslation`이 `titleMeaning.isEmpty`를 보고 번역을 시작한다. 프로바이더가 실패하면 제목이 빈 채로 남아 `뜻 준비 중`(또는 `번역 실패`)이 표시된다.
- 캐시가 있는데도 바뀌는 경우는 ① 프로바이더 실패 후 폴백도 실패, ② `retranslateAll`/설정 변경으로 캐시를 지운 직후, ③ 다른 프로바이더로 바꾸면서 기존 뜻이 무효화된 경우다. 로그(`[MODEL] 번역 프로바이더 실패`, `[MODEL] 글 번역 미완료`)로 확정한다.

## [NEXT]
1. `translateTexts`/`translateArticleBody`에 provider override를 추가하고, 글 단위 캐시 무효화 + 재번역 API를 만든다.
2. ReaderView에 `다시 번역` 팝오버(프로바이더 Picker, 원격이면 모델 Picker, 실행 버튼)를 붙인다.
3. Core 테스트(캐시 키 제거·override 선택) 추가 → `swift test` → Debug 빌드 → PR.
