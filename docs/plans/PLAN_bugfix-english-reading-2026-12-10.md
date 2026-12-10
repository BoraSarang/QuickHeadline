# PLAN — 영어 글에 일본어 발음이 표시되는 버그

## 변경 1줄
영어 글의 발음/원문 링크 등 언어 무관 표시를 언어별로 분기해, 일본어 전용 변환(후리가나·가나→한글)이 영어 글에 적용되지 않게 고친다.

## 영향 3줄
- 참조 지점: `App/Views/ReaderView.swift`의 "다음 글" 카드 `QNPronunciation.title(next)` 무조건 호출, `App/Design/ReadingViews.swift`의 `QNPronunciation`/`middleLineText`, `QuickHeadlineCore/Sources/QuickHeadlineCore/FuriganaEngine.swift`의 일본어 토크나이저.
- 규칙·수치 정본: `AGENTS.local.md`(지원 언어 en+ko, 일본어는 note.com 소스), `docs/DESIGN.md`(도움 모드 언어 분기), `rules/hard.md` §파괴적 변경.
- 예외 조항: 없음. 표시 로직만 수정하며 데이터 스키마·번역 수집 정책은 건드리지 않는다.

## 진단
- `FuriganaEngine.tokenize(_:)`는 언어 인자 없이 호출되면 항상 `.japanese`로 토큰화한다.
- 일본어 토크나이저는 라틴 문자에도 `kCFStringTokenizerAttributeLatinTranscription`을 주고, 이를 `latinToHiragana`로 변환한다. 따라서 영어 제목이 히라가나 발음으로 바뀐 뒤 `KanaHangul`을 거쳐 일본어식 발음처럼 표시된다.
- `QNPronunciation.title`은 이 변환을 언어 확인 없이 수행하고, "다음 글" 카드가 이를 직접 호출한다.

## 수정 (2026-12-10)
1. `QNPronunciation.title`에 `guard article.language.usesFurigana` 추가, 캐시 키를 `ja|제목`으로 언어 구분. 일본어가 아닌 글은 `titleReading`(영어는 핵심 단어 뜻)만 반환한다.
2. "다음 글" 카드의 `Text(QNPronunciation.title(next))`를 `next.middleLineText`로 교체. 빈 문자열이면 줄 자체를 숨긴다.
3. 피드 카드 접근성 라벨의 무조건 `QNPronunciation.title` 호출을 `middleLineText`로 교체하고 빈 값을 제거.
4. 단어 카드의 `RubyText`/발음 줄을 일본어에서만 표시하도록 `showRuby`를 언어에 맞춰 전달. 영어 단어에 가나 후리가나가 붙던 경로를 막았다.
5. 회귀 테스트 4개(`PronunciationLanguageTests`): 영어 토큰 reading=surface·가나 없음, 영어 `reading(for:)` 빈 값, 영어 ruby 없음, 일본어는 가나 유지.

검증: `swift test --package-path QuickHeadlineCore` 227개 0실패, `./Scripts/build.sh Debug` 성공.
남은 확인: 영어 글 "다음 글" 카드·단어 카드 실기 확인(사용자).

[NEXT] 영어 발음 회귀 수정분을 `fix/english-reading-language` 브랜치 → PR → 머지하고, 이어서 번역 실패 표시·재시도와 본문 진입 지연 계측을 처리한다.
