# PLAN_v0.2_macos.md
> 생성일: 2026-11-19 | 플랫폼: macos | 작성자: AI 에이전트 (사용자 결정 반영)
> design_profile: custom | 최소 macOS: 26.0 | 목업: `docs/mockups/feed-reader/` (review)
> 이전 계획: `PLAN_v0.1_macos.md` (부트스트랩)

## 1. 목표 (1줄)
note.com의 실제 글을 읽으면서 모르는 글자를 하나씩 내 것으로 만드는 macOS 읽기 앱. **한 글자라도 읽고 발음할 수 있게, 5%면 성공.**

## 2. 제품 원칙
1. **공부 앱이 아니라 읽기 앱.** 진도·시험·채점·스트릭 없음.
2. **실제 note 글**을 읽는다. 교과서 문장을 만들지 않는다.
3. **한 문장씩.** 전체 글을 한 번에 보여주지 않는다.
4. **강요하지 않는다.** 알림·강제 팝업 없음. 메뉴바는 사용자가 열 때만.
5. **로컬 우선.** 계정·서버·텔레메트리 없음. 글은 로컬 캐시, 오프라인 읽기.

## 3. 확정 결정 (2026-11-19, 사용자)
| 항목 | 결정 |
|---|---|
| 소스 범위 | note 크리에이터·매거진·해시태그·개별 글. 임의 웹사이트는 2차 |
| 읽기 % | 서로 다른 글자 중 아는 글자의 비율(고유 글자 커버리지) |
| 본문 수집 | 공식 RSS + 공개 기사 HTML. 내부 API·검색 스크래핑은 기본 제외 |
| QuickTalk 재사용 | 필요한 모듈만 복사 + 출처 기록 |
| 온보딩 | 카테고리 유지 + "내 사이트 추가" 허용 |
| 최소 macOS | 26.0 (아이콘의 macOS 26+ 전제와 일치) |
| 디자인 프로필 | custom (자체 토큰, 시스템 UI는 native) |

## 4. 범위
### 포함
- 온보딩(관심사 2~3개), 소스 관리(URL 붙여넣기 자동 판별)
- 피드: 제목·작성자·썸네일·예상 읽기 시간·읽기 %
- 리더: 문장 카드, 후리가나, TTS 0.7/0.85/1.0배속, 단어 탭(발음+뜻), 3단계 읽기
- "읽었어요" → 글자 도감·통계, 글자별 5% 미터
- 메뉴바 "오늘의 문장", 플로팅 1문장, 따라읽기 녹음(파형만)
- 로컬 캐시·오프라인, en/ko UI, 다크 모드

### 제외 (2차 이후)
- 임의 웹사이트 본문 추출
- note 검색·내부 API 기반 탐색
- 계정 로그인, 유료/멤버십 글 본문
- 소셜 기능, 동기화, 통계 서버

## 5. note.com 소스 정책
| 소스 유형 | 입력 예 | 수집 방법 | 주기 |
|---|---|---|---|
| 크리에이터 | `note.com/{urlname}` | 공식 RSS `/{urlname}/rss` (최근 25건) | 6시간 |
| 매거진 | `note.com/{urlname}/m/{id}` | 공식 RSS `.../m/{id}/rss` | 6시간 |
| 해시태그 | `note.com/hashtag/{tag}` | 공개 해시태그 HTML의 인기/신규 카드 | 6시간 |
| 개별 글 | `note.com/{urlname}/n/{key}` | 공개 기사 HTML 본문 | 7일 |
| 검색 | — | **사용 안 함** (`/search` robots Disallow) | — |
| 내부 API | — | **사용 안 함** (`/api/*` robots Disallow) | — |

- URL 자동 판별 후 소스 유형을 보여주고 사용자가 확인한다.
- 요청은 **단일 큐, 최소 1.5초 간격**, `ETag`/`If-Modified-Since`, 실패 시 지수 백오프(최대 3회).
- 피드 본문은 한 번에 25건을 받지 않는다. 화면에 보이는 상위 10건부터 **점진 프리페치**하고, 캐시된 글은 즉시 표시.
- `User-Agent`: `QuickNihongo/{version} (macOS; +https://github.com/Borasarang/QuickNihongo)`.
- 원문 링크·작성자·출처 표시. 본문 전문 재배포·번들 포함 금지. 유료 글은 미리보기만 + "note에서 열기".
- 실패 시 원문 열기 폴백. 파서는 소스별 어댑터로 분리해 변경에 견딘다.

## 6. 읽기 % 정의
```
articleChars = 글에서 등장하는 서로 다른 일본어 글자 집합
knownChars   = 사용자가 "읽었어요"로 만난 글자 집합
readingPercent = |articleChars ∩ knownChars| / |articleChars| × 100
```
- 대상: 히라가나·가타카나·한자·々·ー. 구두점·ASCII·숫자·공백 제외.
- 처음에는 0%에서 시작. 첫 문장을 읽으면 2~3%로 점프하는 것이 정상.
- 글을 열 때의 최초 %를 저장해 `3.1% → 6.2%`처럼 **변화**를 보여준다.
- 단어 빈도 가중치는 쓰지 않는다(처음부터 40~50%가 나와 5% 미터가 무너짐).

## 7. 핵심 화면
1. **온보딩**: 관심사 2~3개 → 기본 소스 팩 + 내 사이트 추가(선택) → 시작.
2. **피드**: 사이드바(오늘·피드·도감·기록·소스), 카드(제목/작성자/시간/읽기 %), "짧은 글 먼저".
3. **리더**: 한 문장 카드 + 후리가나 + 3단계(듣기/같이/혼자) + 단어 탭 + "읽었어요".
4. **도감**: 히라가나 46자 그리드, 만난 한자, 오늘 읽은 문장, 가장 많이 읽은 카테고리, 글별 5% 미터.

## 8. 데이터 모델 (SwiftData)
| 엔티티 | 주요 필드 |
|---|---|
| `Source` | id, kind(creator/magazine/hashtag/article), url, title, category, addedAt, lastFetchedAt |
| `Article` | id, sourceID, noteKey, title, author, url, publishedAt, thumbnailURL, bodyPath, charCount, uniqueChars, initialPercent, currentPercent, isPaid, fetchedAt |
| `SentenceProgress` | articleID, index, text, isRead, readAt |
| `KnownCharacter` | character, firstSeenAt, sourceArticleID, count |
| `WordTap` | word, reading, meaning, articleID, tappedAt |
| `DailyStat` | date, sentencesRead, newChars, topCategory |
| `SourcePack` | category, hashtag, seedCreators (번들 JSON) |

- 본문 원문은 DB가 아니라 `Application Support/QuickNihongo/articles/{hash}.html`에 저장(0700/0600). DB에는 경로·해시만.
- 캐시 정책: 피드 6시간, 글 7일, 최대 200편/30일. 사용자가 "캐시 비우기" 가능.

## 9. 아키텍처
```
QuickNihongo.app (SwiftUI, macOS 26)
├─ App: 온보딩·피드·리더·도감·설정·메뉴바·플로팅(NSPanel)
├─ QuickNihongoCore (SPM)
│  ├─ NoteSource / NoteURLParser
│  ├─ NoteClient (RSS, HTML, queue, cache, backoff)
│  ├─ ArticleExtractor (SwiftSoup, 소스별 selector)
│  ├─ FuriganaEngine (CFStringTokenizer + 보정 사전)
│  ├─ SentenceSplitter (NLTokenizer + fallback)
│  ├─ ReadingModel (고유 글자 커버리지)
│  ├─ SpeechService (AVSpeechSynthesizer, ja-JP, 배속)
│  ├─ TranslationService (Translation framework, ja→ko, 캐시)
│  └─ Persistence (SwiftData 모델·마이그레이션)
└─ Resources: Assets.xcassets(아이콘), Localizable.xcstrings(en/ko)
```
- 의존성: `SwiftSoup`(MIT, HTML 파싱) 1개. RSS는 `XMLParser`.
- 프로젝트 생성: **XcodeGen**(`project.yml`)으로 `.xcodeproj` 재생성 가능하게. 번들ID `com.borasarang.QuickNihongo`.
- QuickTalk 재사용: `SpeechCatalog`를 참고하고, LLM 기능을 켤 때 `LLMProvider`·`Keychain`을 출처 표기와 함께 복사. v1 뜻 표시는 시스템 Translation으로 해결(키 불필요).

## 10. 기능 요구사항
### P0 기반
- XcodeGen 프로젝트, `QuickNihongoCore`, 앱 아이콘/메뉴바 아이콘, DebugLogger(계약), en/ko String Catalog, 설정 저장, 빌드 스크립트.
- 메뉴바 상주(MenuBarExtra), 메인 창, 설정 창(시스템 UI 규칙).

### P1 소스·피드
- URL 붙여넣기 → 유형 자동 판별·미리보기 → 추가.
- RSS/해시태그 파싱, 6시간 캐시, 수동 새로고침, 오프라인 표시.
- 카드: 제목·작성자·읽기 시간(글자 수 기반)·읽기 %(점진 계산)·썸네일.
- 정렬: 짧은 글 먼저 / 최신 / 읽기 쉬운 순(가나 비율+길이).
- 상태: 로딩 스켈레톤, 빈 소스, 네트워크 오류·재시도, 레이트리밋 안내.

### P2 리더·도감
- 문장 분리, 후리가나 토글, 3단계(1 듣기 / 2 같이 / 3 혼자), 문장 반복.
- TTS: ja-JP 음성 선택, 0.7/0.85/1.0배속, 단어/문장 하이라이트, 단어 탭 → 발음.
- 뜻: 단어 탭 시 온디바이스 ja→ko 번역(캐시), 언어팩 없으면 안내. 문장 전체 뜻 보기(선택).
- "읽었어요": 문장 읽음 저장 + 글자 도감 반영 + 새 글자 토스트. 채점 없음.
- 도감: 히라가나 46자, 가타카나, 만난 한자. 오늘 문장 수·모은 글자 수·최다 카테고리.
- 5% 미터: 글별 최초 % → 현재 %.

### P3 확장
- 메뉴바 "오늘의 문장"(읽던 글/피드에서 1문장), 클릭 시 해당 문장에서 리더 열기.
- 플로팅 1문장 패널(항상 위 아님, 사용자가 열 때만), 후리가나 토글·재생.
- 따라읽기 녹음: AVAudioEngine 파형, 점수 없음, "한 번 더?"만. 마이크 권한 문구 en/ko.
- (선택) LLM으로 문장 쉽게 바꾸기/뜻 보강. QuickTalk 모듈 복사, 키는 Keychain.

## 11. i18n·접근성
- UI 문자열 전부 `en`/`ko` String Catalog. 일본어 콘텐츠는 번역하지 않음.
- 언어 설정(시스템/English/한국어) 즉시 반영, 키 누락 0.
- 후리가나 ruby, 본문 17pt 이상, 대비 4.5:1, 키보드 포커스, VoiceOver 라벨, reduce motion.

## 12. 성능 예산 (`rules/budgets.json`)
- Cold start ≤1.5s, 메모리 ≤300MB, 60fps.
- 피드 첫 화면: 캐시 ≤400ms, 네트워크 ≤1.2s. 글 열기: 캐시 ≤150ms.
- TTS 시작 ≤300ms. 본문 프리페치 1건당 ≤1.5s 간격.
- 초과 시 WARN + `bd create --label perf` 또는 `docs/TODO.md` 1줄.

## 13. 에러 코드 (`E-MACOS-{CATEGORY}-{NUM4}`)
| 범위 | 용도 | 예 |
|---|---|---|
| NET-0001~ | RSS/HTML/네트워크/레이트리밋/오프라인 | `E-MACOS-NET-0001` 소스 요청 실패 |
| CACHE-0101~ | 캐시 읽기/쓰기/무효화 | `E-MACOS-CACHE-0101` 본문 캐시 손상 |
| RENDER-0201~ | HTML 파싱/본문 추출 실패 | `E-MACOS-RENDER-0201` 본문 셀렉터 불일치 |
| AUDIO-0301~ | TTS/녹음/음성 없음 | `E-MACOS-AUDIO-0301` ja-JP 음성 없음 |
| PERM-0401~ | 마이크 권한 | `E-MACOS-PERM-0401` 마이크 거부 |
| MODEL-0501~ | 번역 언어팩/모델 | `E-MACOS-MODEL-0501` ja→ko 언어팩 없음 |
| STORE-0601~ | SwiftData/파일 저장 | `E-MACOS-STORE-0601` 저장 실패 |

- 사용자 문구는 String Catalog, 로그에만 코드. `[INFO] [NOTE]`/`[ERROR] E-...` 규약.

## 14. 빌드·검증
- `xcodegen generate` → `xcodebuild -project QuickNihongo.xcodeproj -scheme QuickNihongo -configuration Debug -destination 'platform=macOS' -derivedDataPath build build`
- `swift test`(Core), smoke/unit 예산 준수. DebugPanel `[ERROR]` 0건.
- 목업 승인 후 구현. 실기 캡처 1장을 목업과 비교.

## 15. 단계·TODO
| 단계 | TODO | 내용 | 완료 기준 |
|---|---|---|---|
| P0 | T-001 (qn-uq0) | 프로젝트 골격·아이콘·로거·i18n | 빌드/실행, ERROR 0 |
| 계획 | T-002 (qn-8bj) | PLAN·목업 | 목업 승인 |
| P1 | T-003 | 소스·피드·캐시 | 크리에이터/매거진/해시태그 피드 |
| P2 | T-004 | 리더·후리가나·TTS·도감 | 한 글 3단계 완독 |
| P3 | T-005 | 메뉴바·플로팅·녹음 | 사용자 1회 실기 확인 |
| P4 | T-006 | 접근성·오프라인·릴리스 | DoD 통과 |

- MVP는 P0~P2. UI 확인은 단계당 1~2회, 2배 초과 시 중단 보고.

## 16. 리스크 & 롤백
| 리스크 | 영향 | 대응 |
|---|---|---|
| note HTML/RSS 구조 변경 | 피드/본문 파싱 실패 | 소스별 어댑터 + 원문 열기 폴백 + 로그 |
| 레이트리밋/차단 | 새로고침 실패 | 1.5s 큐·캐시·백오프·수동 재시도 |
| 후리가나 오독 | 학습 오류 | 보정 사전·토글·단어 탭 발음 우선 |
| ja→ko 언어팩 미설치 | 뜻 없음 | 안내 + 영어 폴백/문장 번역 |
| 유료/멤버십 글 | 전문 표시 불가 | 미리보기 + note 링크 |
| SwiftData 마이그레이션 | 데이터 손실 | 스키마 버전·백업·비파괴 마이그레이션 |
| QuickTalk 복사 코드 드리프트 | 유지보수 부담 | 출처·버전 기록, 최소 모듈만 |

- 롤백: 단계 착수 전 커밋/태그 `pre-{작업}`. 실패 시 revert 우선. 캐시는 언제든 재생성 가능.

## 17. 완료 기준 (MVP)
- [ ] 크리에이터/매거진/해시태그 URL을 추가해 피드가 뜬다.
- [ ] 글을 열어 3단계로 읽고 "읽었어요"로 글자 도감이 갱신된다.
- [ ] 후리가나·0.7배속 TTS·단어 탭 발음/뜻이 동작한다.
- [ ] 읽기 %가 글자 커버리지로 계산되고 글별 변화가 보인다.
- [ ] en/ko 키 누락 0, ERROR 0, smoke+unit 통과, 빌드 성공.
- [ ] 공식 RSS+공개 HTML만 사용하고 내부 API/검색을 호출하지 않는다.
- [ ] `.agent/SESSION.md`·TODO·CHANGELOG 최신, bd close.

## 18. 목업·승인
- 경로: `docs/mockups/feed-reader/index.html` (review)
- 화면: `01-onboarding`, `02-feed`, `03-reader`, `04-collection`
- 뷰포트 1280×800, en/ko, light/dark, `?state=empty|loading|error|add-source`, `?clean=1`
- 승인 후 `status: approved` + tag `design-feed-reader-v1`. 이후 수정은 v2.
