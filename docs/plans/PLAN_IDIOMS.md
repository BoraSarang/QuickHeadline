# PLAN — 숙어·관용구 표시 (v0.1)

> 상태: 진행 중 (2026-12-07)
> 요청: "숙어/표현 표시" — 읽기 화면에서 관용구를 알아볼 수 있게 한다.
> 정본: 이 문서. 데이터 파일 `QuickHeadlineCore/Sources/QuickHeadlineCore/Resources/idioms.json`.

## 1. 목표

일본어 기사를 읽다가 관용구·숙어를 만나면:

- 본문 문장 카드에 해당 표현이 **정적 칩**으로 표시된다(누르지 않아도 보임).
- 우측 레일 "이 글의 표현" 카드에 글 전체에서 찾은 표현이 **읽기 + 한국어 뜻**과 함께 모인다.
- 사전에 없는 글은 카드가 아예 나오지 않는다. 본문 레이아웃은 그대로다.

영어 기사에는 적용하지 않는다(일본어 전용). `data.json` 스키마·정렬·번역 파이프라인은 건드리지 않는다.

## 2. 데이터

오프라인 번들 JSON. 네트워크 호출 없음.

```json
{
  "version": 1,
  "entries": [
    { "term": "頭が下がる", "reading": "あたまがさがる", "meaning": "존경심이 들다" },
    { "term": "気が置けない", "reading": "きがおけない", "meaning": "마음을 터놓을 수 있다" }
  ]
}
```

- `term`: 표기(한자 포함). `reading`: 히라가나 읽기. `meaning`: 한국어 뜻 한 줄.
- 초기 수록: JLPT N3~N2 빈출 관용구 80~120개. 앱 번들에 포함되는 정적 자산이므로 저작권 문제가 없는 **직접 작성한 뜻풀이**만 넣는다.
- 파일 위치는 Core SPM 리소스로 두어 테스트에서도 같은 로더를 쓴다.

## 3. 탐지

`IdiomDictionary` (QuickHeadlineCore):

1. 로드 시 term을 정규화: 공백(전각 포함) 제거, ASCII 전각→반각.
2. 첫 글자 인덱스(`[Character: [Entry]]`)를 만들고 각 버킷은 길이 내림차순 정렬.
3. `matches(in:)`: 문장을 정규화한 뒤 앞에서부터 훑으며 첫 글자가 같은 후보만 비교, **최장 일치** 채택. 채택된 구간은 건너뛰어 중복을 막는다.
4. 결과 `IdiomMatch`: `idiom`, `range`(원문 기준 `NSRange`), `surface`.
5. 같은 문장에서 같은 표현은 한 번만. 글 단위 집계는 `term` 기준 중복 제거.

정규화 기준은 토큰 `surface`가 아니라 `Sentence.text`다. 토큰은 공백 제거형이라 위치 계산이 어긋난다.

## 4. UI

- `ReaderView.rightRail`: "이 글에서" 카드 아래에 `IdiomRailCard`. 표현이 0개면 렌더하지 않는다.
  - 행: `term`(15pt) + `reading`(11pt, jade) + `meaning`(12.5pt, textSoft).
  - 최대 8개, 나머지는 "+N개" 텍스트.
- `SentenceCard`: 토큰 줄 아래에 표현이 있으면 `IdiomStaticChip` 가로 흐름. 탭 액션 없음, `accessibilityLabel`만 제공.
- 색·간격은 기존 `QNCard`/`QNColor`/`QNFont` 토큰만 사용한다. 새 디자인 토큰 없음.

## 5. 테스트

- `IdiomDictionaryTests`
  - 공백이 섞인 문장에서도 탐지된다.
  - `頭が下がる`와 `頭が下がる思い`가 함께 있을 때 최장 일치를 고른다.
  - 겹치는 표현은 한 번만, 중복 term은 집계에서 하나.
  - 사전에 없는 문장은 빈 배열.
  - 번들 JSON 디코딩·정렬(길이 내림차순) 확인.

## 6. 검증·배포

1. `swift test --package-path QuickHeadlineCore`
2. `./Scripts/build.sh Debug` → `./Scripts/build.sh Release`
3. 사용자 실기 확인: 일본어 글에서 레일 카드·본문 칩 확인(설치본 덮어쓰기).
4. `feat/idioms` 브랜치 → PR → 머지. main 직접 push 금지.

## 7. 예외·한계

- 활용형(「頭が下がった」)은 기본 미지원. 필요하면 후속으로 표제어 어간 매칭을 추가한다.
- 사전에 없는 표현은 표시되지 않는다. 오탐보다 누락을 택한다.
- 읽기 데이터가 없는 term은 `reading`을 빈 문자열로 두고 표기만 보여준다.
