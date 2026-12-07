# PLAN — 읽어 주는 소리와 본문 표시 동기화 (v0.1)

> 요청(2026-12-07): "글을 읽어 줄 때 소리와 읽고 있는 글을 매칭해서 표시할 수 있을까?"
> 변경 1줄: 재생 중인 문장 안에서 지금 읽는 **토큰/구절**을 금색 밑줄·배경으로 표시한다(리더의 문장 카드).

## 영향 3줄
- 참조 지점: `App/Services/SpeechService.swift`(Apple `willSpeakRangeOfSpeechString`·Edge 자막 cue), `App/Views/ReaderView.swift`의 `SentenceCard`/`TokenChip`, 플로팅 카드 뷰, `AppModel.playArticle`(문장 재생 경로).
- 규칙·수치 정본: `rules/workflow.md` §8(실기 확인은 사용자), `docs/DESIGN.md`(색·모션 토큰), 성능 예산 macOS memory ≤300MB — 하이라이트는 문장당 1회 재계산, hover와 동일하게 카드 로컬 상태.
- 예외 조항: 화면 클릭·스크린샷 자동화 금지. 실기 판정은 사용자에게 1줄 절차로 넘긴다.

## 왜 가능한가
- `Sentence.tokens`의 `surface` 연결이 `Sentence.text`와 **정확히 일치**(실데이터 80편 검사, 불일치 0) → 발화 문자 범위를 토큰 인덱스로 바로 매핑할 수 있다.
- Apple 음성: `AVSpeechSynthesizerDelegate.speechSynthesizer(_:willSpeakRangeOfSpeechString:utterance:)`가 **단어 단위 NSString 범위**를 준다. 추가 비용 0.
- Edge 음성: `edge-tts` CLI의 `--write-subtitles`는 **문장 단위 cue만** 준다(단어 하이라이트 불가). 대신 같은 venv의 Python에서 `edge_tts.Communicate(..., boundary="WordBoundary")`로 **단어별 offset/duration(100ns)** 을 받아 미디어와 함께 JSON 사이드카로 캐시한다. 실측상 토큰 `surface`와 대응하며, 구두점·숫자는 한 경계로 묶인다.
- Python 헬퍼를 쓸 수 없으면(비 venv 설치) Edge는 문장 하이라이트만 유지한다(기존 동작과 동일).

## 단계
1. **코어/서비스** — `SpeechService`에 `@Published var currentSpokenRange: NSRange?`(현재 문장 기준 UTF-16 범위) 추가. Apple delegate에서 갱신, 문장 전환 시 nil.
2. **Edge 단어 타이밍** — 같은 캐시 키로 `(media.mp3, timing.json)`을 만든다. Python 헬퍼 `edge_tts_helper.py`가 `Communicate(..., boundary="WordBoundary")` 하나로 미디어와 경계 JSON을 동시에 쓴다. Swift는 JSON을 `[SpeechCue(start,end,text)]`로 디코드해 `AVAudioPlayer.currentTime`과 대조한다. 헬퍼를 못 쓰면 Edge는 문장 하이라이트만 유지(폴백).
3. **표시** — `SentenceCard`에 `spokenRange` 전달, 토큰별 문자 오프셋을 누적해 겹치는 토큰에 금색 밑줄(`QNColor.gold`) + 은은한 배경. 자동 스크롤은 하지 않는다(사용자 스크롤 방해 금지). 플로팅 카드는 본문 문장이 없어 **동기화 대상이 아니다**.
4. **검증** — `swift test`, Debug/Release 빌드, 실데이터 문장으로 범위→토큰 매핑 단위 테스트(Apple 범위 시뮬레이션·경계 JSON 파서). 실기 확인은 사용자.

## 하지 않는 것
- 단어 단위 오디오 정렬을 위한 강제 정렬(forced alignment) 도입 없음 — 지연·메모리 비용이 크다.
- 자동 스크롤·확대 없음. 읽기 위치 표시만.
- `data.json` 스키마 변경 없음(자막은 `~/Library/Application Support/QuickHeadline/tts/` 캐시에만).

## [DONE] 2026-12-07
구현·자동 검증·실기 확인 완료. `swift test` 182개 0실패, Debug/Release 빌드 성공,
Edge 헬퍼 실호출로 mp3+JSON cue 생성 확인. 사용자 실기: 긴 제목 플로팅 카드 호버 시
잘림 없음, 문장·상단 제목·카드 제목 하이라이트가 실제 읽는 단어와 일치(Edge·Apple).
구버전 캐시(mp3만 있음)는 사이드카가 없어 문장 하이라이트만 동작한다.

### 2026-12-07 정확도 보정 (qn-hj7)
- 원인: Edge WordBoundary 는 `はし` + `゙め`처럼 결합 문자(NFD)를 단어 중간에서 쪼개고,
  `で`를 `て`로 적는 등 청취음 표기가 원문과 다르다. NFC 원문과 단순 substring 비교 시
  cue·토큰 매칭이 실패해 하이라이트가 자주 빠졌다.
- 수정: `SpeechCueMapper`가 본문과 cue/토큰을 NFD 로 분해하고, 결합 문자·공백·문장부호를
  무시하며, 작은 가나를 큰 가나로 접어 비교한다. 반환 범위는 원문 UTF-16 좌표 그대로다.
- 회귀 테스트 4개 추가(결합 문자 분리, 탁점 불일치, 작은 가나, 토큰 NFD).
