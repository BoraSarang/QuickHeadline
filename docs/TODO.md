# TODO.md
> 제품 백로그(릴리스 단위). 실행 원장은 bd issue다.
> 작업을 시작하면 T-번호 옆에 bd ID를 적는다.

## 진행 중
- [x] T-018 macos 읽어 주는 소리-본문 단어 하이라이트 — 재생 중인 문장 안에서 지금 읽는 토큰을 금색 배경·밑줄로 표시. Apple 음성은 `AVSpeechSynthesizerDelegate.willSpeakRangeOfSpeechString`, Edge 음성은 번들 파이썬 헬퍼가 `WordBoundary` 타이밍을 mp3와 JSON 사이드카로 함께 캐시해 사용. 헬퍼가 없거나 구캐시면 기존 문장 하이라이트만 유지. 자동 스크롤 없음, `data.json` 스키마 불변. `swift test` 182개 0실패(정규화 회귀 4개 포함), Debug/Release 빌드 성공, 헬퍼 실호출로 cue 5개·mp3+JSON 생성 확인, Swift `synthesize → cues` 왕복 테스트 1회 통과. 제목·플로팅 카드까지 확장(`SpeechService.currentTitleArticleID` + `RubyText`/`RubyNSView`의 `highlightRange`). 12-07 정확도 보정: Edge cue의 NFD 결합 문자 분리·탁점/청취음 차이(`て`↔`で`)·작은 가나 차이를 `SpeechCueMapper`가 흡수하도록 재작성. Release 설치본 12-07 16:2x 덮어쓰기 완료. **실기 확인 완료(12-07)**: 화면이 꽉 찬 상태에서 긴 제목 플로팅 카드 호버 시 잘림 없음, 문장·상단 제목·카드 제목 하이라이트가 실제 읽는 단어와 일치(Edge·Apple). · bd: qn-hj7 (closed)
- [ ] T-017 macos 게임 v0.2 1·2·3단계 — **1단계**: 오늘의 도전·별·도장판·새 놀이 2개·단어 재료 확장. 날짜 시드 모드 순환(`DailyChallenge`), `games.progress.v1`(별·일별 도장), 로비 상단 도전 카드 + 이번 달 도장 격자, `어디서 봤더라`(문장→출처 제목 4택)·`틀린 글자`(비슷한 글자 1개 찾기), glossary 단어를 이미 본 단어로 인정해 단어 짝·사슬 잠금 해제. **2단계**: 정해진 판 短編集 5챕터×6판(30판) — `CuratedCatalog`, 별 5/10/15/20 챕터 해금, 판 순차 해금, 로비 챕터 목록·판 칩, 게임창 短編集 헤더, 가나 듣기 3글자·문장 4개 판 완료, 히라가나↔가타카나 짝. **3단계**: 이번 주 도전 — ISO 주차로 도는 6테마(旅·食·自然·言葉·夜·思い出)×3판(기억·단어·문장), 주차별 완료 id(`w-주차-테마-번호`), 세 판 완료 시 栞 1장(`b-주차-테마`)·栞帖, 로비 주간 카드·진행 칩. 새 형식 2개: `기억 뒤집기`(3~6쌍, 일본어 가나↔읽기·영어 단어↔뜻), `가나 빙고`(5×5 25자, 앱이 두 번 읽는 가나 찾아 한 줄 완성). `swift test` 169개 0실패, 문자열 672키 en/ko 누락 0, Debug/Release 빌드·설치. 남은 일: 실제 창에서 도전 카드·도장·새 놀이 4개·단어 놀이 해금, 短編集 챕터 1 진행, 이번 주 도전 3판 → 栞帖 확인 · bd: qn-rog.1, qn-rog.2, qn-rog.3
- [ ] T-016 macos 플로팅 카드 크래시 수정 — 카드 NSPanel(482×281)이 `updateAnimatedWindowSize`와 프레임 애니메이션 사이에서 AppKit 제약 업데이트 루프(22회 한도 초과)에 걸려 SIGTRAP으로 종료되던 문제. `host.sizingOptions = []`로 SwiftUI의 창 크기 관리를 끄고, NSHostingView를 일반 NSView 컨테이너에 담고, `contentMinSize`/`contentMaxSize`를 고정. `swift test` 129개 0실패, Debug/Release 빌드 성공. 남은 일: 실사용에서 카드 자동 닫힘 시 크래시 없음 확인 · bd: qn-bj5
- [ ] T-013 macos 글자 도감 게임 — 사용자가 본 가나·단어·문장만 재료로 쓰는 이스터 에그 게임. 기존 3모드 + 새 5모드(글자 길·숨은 글자·문장 공작소·단어 사슬·소리 글자) 구현·테스트(129개)·Debug/Release 빌드 완료. 읽은 뒤 사이드바에 나타나는 `한 판` 로비(추천 1개 + 다른 놀이 + 재료 요약) → 별도 게임창(`Window` id `game`), 밤색 배경·和紙 보드·紙牌 카드·判子, 헤더 아래 가로 스크롤 모드 스트립. 영어 진입은 `한 판` 섹션으로 해결. 남은 일: 실제 창에서 8모드·영어 로비 확인(특히 소리 글자 TTS·오답 흐림) · bd: qn-c84
- [ ] T-011 macos 제품 콘셉트 정렬 — `docs/PRODUCT.md` v0.2. 언어별 표시 형식(일본어 원문+후리가나, 영어 원문만), 리더 `도움 보기`, 3줄 도움 모드 유지 구현·테스트(92개)·Debug 빌드 완료. 남은 일: 새 빌드에서 표시 설정·도움 보기 실제 확인 · bd: qn-bju
- [ ] T-010 macos 일반 설정 앱 동작·AI 호출 계측·설정 정렬·저장 성능 — Dock/로그인/시작 창 설정, `translation-usage.json` 계측과 AI 호출 카드, 260pt 공통 정렬, compact+백그라운드 저장, 플로팅 자동 읽기 Edge 무응답 폴백(8초 watchdog·15초 타임아웃). 코드·테스트(92개)·Release 빌드·설치 완료. 남은 일: 새 빌드에서 설정 3종·정렬·AI 카드 실제 확인 · bd: qn-pra, qn-eac, qn-bzo, qn-4eo, qn-qpz
- [ ] T-009 macos 언어별 번역 라우팅·플로팅 언어 방식 — 콘텐츠 언어마다 프로바이더·모델 배정, 플로팅 로테이션/무작위. 코드·테스트(88개)·Debug 빌드·README/CHANGELOG 완료. 남은 일: 설정 화면에서 언어별 선택, 플로팅 로테이션/무작위 실제 확인 · bd: qn-5ft
- [ ] T-006 macos 릴리스 준비 — Release 빌드·ZIP·체크섬·`docs/RELEASE.md` 완료, **v0.2.0 GitHub Releases 게시 완료(2026-12-07)** — ZIP/DMG/체크섬, ad-hoc 서명. CI 태그 워크플로는 macOS arm64 러너 용량 부족으로 취소되어 로컬 산출물로 게시(`RELEASE.md` §4 대체 절차). 남은 일: Developer ID 서명·공증 · bd: qn-9h4
- [ ] T-008-g macos QuickHeadline 전환 P6~P7 — 자동 검증 완료(Release 빌드, `swift test` 77, Edge 캐시 재사용·비우기, 영어 3줄 데이터, 번역 펌프 재시도, NPR 본문 재추출). 남은 일: 화면 스모크(언어 전환·영어 3줄·Edge 폴백 토스트)와 영어 pending 백필(앱이 백그라운드에서 계속 처리) · bd: qn-1rt. 하위 T-008-a~f는 완료(아래 완료 절).

## 리뷰 개선 (2026-12-10)
> 근거·실측: `docs/plans/PLAN_review-2026-12-10.md`. 실기 확인은 `docs/plans/SMOKE_CHECK_2026-12-10.md`.
- [x] T-022 macos P0-2 PR CI·릴리스 보강 — `.github/workflows/ci.yml`(PR/main: Core 테스트 + Debug 빌드, concurrency, 30분 제한), `release.yml`에 `workflow_dispatch`·concurrency·60분 제한·Developer ID 조건부 서명/공증, `Scripts/sign-release.sh`. YAML·스크립트 문법 검증 완료. 남은 일: 원격 PR에서 CI 첫 실행 확인 · bd: qn-jsr
- [x] T-023 macos P1-1/P1-2 Core 추출 — `AppQueries.swift`(다음 글·노출 선택·진행률·카테고리 집계) 신규, `AppModel` 위임, `AppQueriesTests` 12개 추가. `swift test` 223개 0실패, Debug 빌드 성공. 남은 일: App 레이어 UI/서비스 회귀 테스트 확대 · bd: qn-sph, qn-u39
- [x] T-024 macos P2-1 웹 번역 엔진 실패 계측 — `TranslationUsageStore.recordFailure`(실패·폴백 버킷·최근 실패 200건), 번역·glossary·연결 테스트 catch 기록, 설정 `AI 호출` 카드에 `실패·폴백` 줄, 리포트 복사에 실패 섹션. Debug 빌드 성공. 남은 일: 실기 확인(체크리스트 §0) · bd: qn-l1b
- [x] T-025 macos P0-1 실기 확인 체크리스트 — `docs/plans/SMOKE_CHECK_2026-12-10.md` 작성. 사용자 확인 대기 · bd: qn-o4z
- [ ] T-026 macos P2-2 게임 확장 동결 판단 — **대기(사용자 결정 2026-12-10: 착수하지 않음)**. 플레이 데이터(로비 진입·완주) 먼저 보고 계속/중단 결정 · bd: qn-5fx
- [ ] T-027 macos P2-3 소스 첫 추가 온보딩 — **대기(사용자 결정 2026-12-10: 착수하지 않음)**. 추천 팩 원클릭 추가 검토 · bd: qn-yoa
- [ ] T-028 macos P3 성능 기준선 — 콜드 스타트·메모리 1회 실측 후 Perf 이슈에 기록 · bd: qn-nqk
- [ ] T-029 macos XS 정리 — 원격 `fix/tts-highlight-hover` 삭제(사용자 확인 대기), TODO T-008 중복 정리(완료) · bd: qn-es7

## 향후·보류
- [ ] T-012 macos 소스 확장 v0.1 — `docs/plans/FUTURE_SOURCES_v0.1.md`. 현재 12개 소스 전부 시드, 사용자 추가 0. 검증된 note.com·RSS 소스 추가, 언어 명시 선택, 고정 카테고리, 소스 상한·회차 예산, 소스별 상태/백오프. **콘셉트 확정 후, 지금 구현하지 않음** · bd: qn-lfm

## 완료
- [x] T-021 macos 번역 웹 엔진(구글·엣지·파파고) — API 키·모델·주소 없이 동작하는 비공식 웹 엔진 3종을 번역 프로바이더로 추가. `WebTranslateClient`(40문단/4,000자 청킹, 병렬 2/2/1, 타임아웃 20/20/25초, 파파고 순차 재요청, 한국어 문단 원문 유지)를 Core로 이식하고 언어별 라우팅·Apple Translation 폴백을 유지. 설정에 외부 전송 고지와 웹 경고 박스, 입력 필드 숨김. `data.json` 스키마·번역 파이프라인 불변, 기본 공급자 Apple FM 유지. 웹 테스트 11개 포함 `swift test` 전체 통과, Debug/Release 빌드·설치(0.2.0) 완료. 사용자가 설정에서 공급자 추가·번역 실기 확인(12-07) · bd: qn-6ha (closed)
- [x] T-020 macos 리더 레일 출처·다음 글 언어 + 소리 글자 연속 플레이 — 레일 링크를 실제 글 도메인 기준으로 표시(host 없으면 note.com), `다음 글`은 현재 글과 같은 언어만 고르도록 필터. 소리 글자는 완료 카드에서 `다음 글자`로 새 문제를 바로 시작하고 정답 기록을 초기화. 사용자가 설치본에서 3가지 모두 실기 확인(12-07) · bd: qn-aqi (closed)
- [x] T-019 macos 숙어·관용구 표시 — 일본어 본문에서 `IdiomDictionary`(약 120개, 오프라인)로 표현을 찾아 문장 카드 아래 정적 칩 + 리더 오른쪽 `이 글의 표현` 카드(최대 8개, 나머지 `+N개`)로 보여 준다. 공백 제거·전각 ASCII 정규화 후 최장 일치, 같은 문장 같은 표현 1회, 일본어 글에만 적용. 뜻은 직접 작성, `data.json` 스키마·번역 파이프라인 불변. `swift test` 200개 0실패, Debug/Release 빌드 성공. 사용자가 설치본에서 일본어 글 칩·레일 카드 실기 확인(12-07) · bd: qn-x8i (closed)
- [x] T-015 macos 리더 듣기 제목 포함 — `이 글 듣기`가 제목을 건너뛰고 본문만 읽던 문제. `SpeechService` 큐에 제목 항목을 넣어 제목 → 본문 순서로 읽고, 제목은 글자로만 기록(문장 수 제외). 특정 문장 재생은 제목 없음. `swift test` 129개 0실패, Release 빌드·설치. 사용자가 실제 창에서 제목 → 본문 순서 확인 · bd: qn-1bj (closed)
- [x] T-014 macos 리더 스크롤·번역 진행 표시 — 문장 카드 hover 로컬화·LazyVStack·문장 발음/토큰 후리가나 캐시로 스크롤 끊김 수정(실데이터 132ms/회 → 0.3ms/회). 뜻을 표시하는 상태에서는 본문 번역 배너와 `번역 중…` 자리표시자를 항상 보여 주고, 읽는 글의 본문 번역이 끝날 때까지 배경 제목 번역을 멈춤. `swift test` 129개 0실패, Release 빌드·설치. 사용자가 실제 창에서 스크롤·번역 배너 확인 · bd: qn-rdb (closed)
- [x] T-008-a macos QuickHeadline P0 — 저장 포맷 v2 호환, `ContentLanguage`, 아이콘 2종 적용
- [x] T-008-b macos QuickHeadline P1~P2 — 영어 RSS 6개, Atom/RSS·JSON-LD·본문 추출, 언어별 번역·glossary·캐시 키
- [x] T-008-c macos QuickHeadline P3 — 언어 전환 UI, 영어 3줄, 글자 도감·후리가나 분기, 설정 언어 페이지
- [x] T-008-d macos QuickHeadline P4 — Edge TTS 합성·MP3 캐시·프리페치·prune·Apple 폴백·설정 UI
- [x] T-008-e macos QuickHeadline P5 — 라운드로빈 번역, 문맥 glossary, Apple 폴백, 언어별 재번역·프로바이더 테스트
- [x] T-008-f macos QuickHeadline P6 — 구 `QuickNihongo` 데이터·설정·API 키 이관 확인(원본 보존), README/CHANGELOG/TODO 갱신
- [x] T-000 초기 세팅 (공통 규칙 부트스트랩, bd 초기화, docs 구조)
- [x] T-002 macos PLAN v0.3 + 노출 목업 8종 — `docs/plans/PLAN_v0.3_macos.md`, `docs/mockups/feed-reader/` · bd: qn-8bj
- [x] T-001 macos 초기 앱 골격 (XcodeGen/SPM, 아이콘, DebugLogger, i18n en/ko, 빌드) — `PLAN_v0.3` P0 · bd: qn-uq0
- [x] T-003 macos 소스·수집 — URL 판별, 크리에이터/매거진/해시태그 RSS, 개별 글, 30분 수집, 단일 큐·1.5초·캐시·백오프, 제목·본문 저장, 발음/뜻 3줄 파생
- [x] T-004 macos 플로팅·메뉴바 — ExposureScheduler, NSPanel 슬라이드, 30분/12초, 자동 읽기 1회, 메뉴바 팝오버, 조용한 시간·집중 모드·전체 화면·저전력
- [x] T-005 macos 본문·단어·도감 — 문장 3줄, Core Text 후리가나, TTS, 단어 탭, 자동 글자 기록, 5% 미터, 7일 기록
- [x] T-006-a macos 온보딩·설정·접근성·README en/ko — 온보딩 2단계, 설정 6페이지, reduce motion, String Catalog 370키
- [x] T-007 macos 번역 프로바이더·설정 창 분리 — OpenAI 호환·Ollama 추가/편집/선택, 모델 목록·연결 테스트·전체 다시 번역, SwiftUI `Settings` scene(⌘,) · bd: qn-e71

## Perf 이슈
- 없음
