# PLAN_v0.3_macos.md
> 생성일: 2026-11-19 | 개정: 2026-11-19 (v0.3 — 노출 중심 재구성) | 플랫폼: macos
> design_profile: custom | 최소 macOS: 26.0 | 목업: `docs/mockups/feed-reader/` (review)
> 이전 계획: v0.2 (v0.3에서 대체, 이 파일로 개명)

## 1. 목표 (1줄)
note.com의 새 글을 하루 몇 번, **3줄로 조용히 보여주는** macOS 앱. 읽고 싶으면 열고, 아니면 흘려보낸다. **한 글자라도 읽고 발음할 수 있게, 5%면 성공.**

## 2. 제품 원칙
1. **노출이 제품이다.** 메인 화면은 보관함이고, 중심은 플로팅이다.
2. **공부 앱이 아니라 읽기 앱.** 진도·시험·채점·스트릭·강요 알림 없음.
3. **항상 3줄.** 일본어 / 한국어 발음 / 뜻. 목록·플로팅·본문·단어가 같은 단위를 쓴다.
4. **포커스를 빼앗지 않는다.** 알림 센터·배지·알림음 없음. 조용한 시간과 집중 모드에서 쉰다.
5. **실제 note 글**을 읽는다. 교과서 문장을 만들지 않는다.
6. **로컬 우선.** 계정·서버·텔레메트리 없음. 글은 로컬 캐시, 오프라인 읽기.

## 3. 확정 결정 (2026-11-19, 사용자)
| 항목 | 결정 |
|---|---|
| 중심 화면 | 메뉴바 상주 + 주기적 플로팅 노출. 메인 창은 보관함/읽기 |
| 플로팅 내용 | 기사 **제목만** 3줄 (본문은 클릭 후) |
| 발음 줄 | **한국어 발음** (가나→한글 대응표). 필요 시 후리가나 병기 |
| 자동 읽기 | 나타날 때 **1회 자동**, 0.7× 기본. 설정에서 끔/속도/음성 |
| 기본 리듬 | **30분마다 / 12초 유지** (설정 변경 가능) |
| 3단계 읽기 | **제거** (듣기→같이→혼자). 3줄 + 재생 + 단어 탭만 |
| 글자 기록 | **재생·단어 탭 시 자동**. "읽었어요" 버튼 없음 |
| 소스 범위 | note 크리에이터·매거진·해시태그·개별 글. 임의 웹은 2차 |
| 읽기 % | 서로 다른 글자 중 아는 글자의 비율(고유 글자 커버리지) |
| 본문 수집 | 공식 RSS + 공개 기사 HTML. 내부 API·검색 스크래핑 제외 |
| QuickTalk 재사용 | 필요한 모듈만 복사 + 출처 기록 |
| 온보딩 | 카테고리 2~3개 + "내 note.com 사이트 추가" + 노출 리듬 |
| 최소 macOS | 26.0 |
| 디자인 프로필 | custom (자체 토큰, 시스템 UI는 native) |

## 4. 3줄 표현 (제품의 기본 단위)
```
1. 京都で、ひとり旅                    ← 일본어 (한자 위 후리가나 선택)
2. 쿄-토데, 히토리타비                  ← 한국어 발음
3. 교토에서, 혼자 여행                  ← 뜻
```
- **목록 행, 플로팅 카드, 본문 문장, 단어 카드**가 모두 이 3줄을 쓴다.
- 후리가나는 1줄 위에 작게 얹는다(토글). 3줄 수는 유지.
- ▶를 누르면 1줄을 읽는다. 단어를 누르면 그 단어가 같은 3줄 카드로 열린다.
- 예: `喫茶店 / 킷사텐 / 찻집`, `少し / 스코시 / 조금`.

### 4.1 한국어 발음 생성 규칙 (온디바이스, 결정적)
- 가나→한글 대응표를 기본으로 하고, 아래 규칙을 보정한다.
- 장음: `-` (쿄-토, 도-쿄-, 오-사카, 코-히-). 예: `けーき` → 케-키.
- 촉음: 받침 `ㅅ` 또는 동화 (갓코-, 잇쇼, 킷사텐).
- `ん`: 받침 `ㄴ` (신분, 간바레). 뒤 음에 따라 `ㅁ`/`ㅇ` 동화.
- 조사: `は`→와, `へ`→에, `を`→오.
- `づ/ず`는 모두 `즈`, `ぢ/じ`는 모두 `지`로 표시(입력 구분용 `_`는 표시하지 않음).
- 예외 단어는 보정 사전(`今日→쿄-`, `大人→오토나`)으로 처리.
- 기계 번역을 쓰지 않으므로 오프라인·즉시·무료. 발음은 "읽는 법"이지 번역이 아니다.

## 5. 범위
### 포함
- 온보딩: 카테고리 → note.com 사이트 추가(선택) → **노출 리듬/미리보기**
- 수집: 설정 카테고리의 note 글 **제목·본문**을 주기적으로 저장 (읽지 않아도 보관)
- 메뉴바: あ 아이콘 상주, 클릭 시 다음 소식·지금 보기·일시정지·앱 열기·설정·종료
- 플로팅: 설정 간격마다 제목 3줄, 자동 1회 읽기, 유지 시간 후 슬라이드 아웃
- 메인 창(피드): 3줄 뉴스 목록, 카테고리 필터, 읽기 %, 새 소식/전체
- 본문: 문장별 3줄, 후리가나, TTS, 단어 탭(3줄 카드), 원문 링크
- 글자 도감·5% 미터·통계 3종 (오늘 문장 수 / 모은 글자 수 / 최다 카테고리)
- 설정: 카테고리, 노출 간격·유지 시간, 자동 읽기·음성·속도, 조용한 시간, 수집 주기
- 로컬 캐시·오프라인, en/ko UI, 다크 모드

### 제외 (2차 이후)
- 임의 웹사이트 본문 추출
- note 검색·내부 API 기반 탐색
- 계정 로그인, 유료/멤버십 글 본문
- 소셜 기능, 동기화, 통계 서버
- 따라읽기 녹음은 P4 선택 기능(파형만, 점수 없음)

## 6. note.com 소스 정책
| 소스 유형 | 입력 예 | 수집 방법 | 주기 |
|---|---|---|---|
| 크리에이터 | `note.com/{urlname}` | 공식 RSS `/{urlname}/rss` (최근 25건) | 30분(설정) |
| 매거진 | `note.com/{urlname}/m/{id}` | 공식 RSS `.../m/{id}/rss` | 30분 |
| 해시태그 | `note.com/hashtag/{tag}` | 공개 해시태그 HTML의 인기/신규 카드 | 30분 |
| 개별 글 | `note.com/{urlname}/n/{key}` | 공개 기사 HTML 본문 | 7일 캐시 |
| 검색 | — | **사용 안 함** (`/search` robots Disallow) | — |
| 내부 API | — | **사용 안 함** (`/api/*` robots Disallow) | — |

- URL 자동 판별 후 소스 유형을 보여주고 사용자가 확인한다.
- 요청은 **단일 큐, 최소 1.5초 간격**, `ETag`/`If-Modified-Since`, 실패 시 지수 백오프(최대 3회).
- 새 글 확인 기본 30분. 화면에 보이는 상위 10건부터 점진 프리페치.
- `User-Agent`: `QuickNihongo/{version} (macOS; +https://github.com/Borasarang/QuickNihongo)`.
- 원문 링크·작성자·출처 표시. 본문 전문 재배포·번들 포함 금지. 유료 글은 미리보기만 + "note에서 열기".
- 실패 시 원문 열기 폴백. 파서는 소스별 어댑터로 분리.

## 7. 읽기 % 정의
```
articleChars   = 글에서 등장하는 서로 다른 일본어 글자 집합
knownChars     = 사용자가 재생·단어 탭으로 만난 글자 집합
articlePercent = |articleChars ∩ knownChars| / |articleChars| × 100
overallPercent = |collectedChars ∩ knownChars| / |collectedChars| × 100
```
- 대상: 히라가나·가타카나·한자·々·ー. 구두점·ASCII·숫자·공백 제외.
- 글을 열 때 최초 %를 저장해 `5.1% → 5.4%`처럼 **변화**를 보여준다.
- 단어 빈도 가중치는 쓰지 않는다.
- 5% 미터는 `overallPercent`를 기본으로 하고, 글별 %는 목록·본문 배지에 쓴다.

## 8. 핵심 화면
1. **온보딩**: 카테고리 2~3개 → note.com 사이트 추가(선택) → **노출 리듬 + 플로팅 미리보기**.
2. **메뉴바(05)**: 상주. 다음 소식까지 남은 시간, 지금 하나 보기, 일시정지, 앱 열기/설정/종료.
3. **플로팅(06)**: 화면 우측 상단 슬라이드 인. 제목 3줄 + 자동 읽기 + 유지 시간 프로그레스. 클릭 시 해당 글 본문.
4. **피드(02)**: 3줄 뉴스 목록. 읽지 않아도 보관. 카테고리 필터, 읽기 % 링, 빈/오류 상태.
5. **본문(03)**: 제목 3줄 + 문장별 3줄. 단어 탭 → 3줄 단어 카드. 우측 레일에 새 글자·5% 미터·듣기.
6. **도감(04)**: 히라가나 46자, 만난 한자, 글자 상세, 5% 미터, 통계 3종.
7. **설정(07)**: 카테고리, 노출 간격·유지 시간, 3줄 표시(후리가나/발음/뜻), 자동 읽기, 조용한 시간, 수집.

## 9. 데이터 모델 (SwiftData)
| 엔티티 | 주요 필드 |
|---|---|
| `Source` | id, kind(creator/magazine/hashtag/article), url, title, category, addedAt, lastFetchedAt |
| `Article` | id, sourceID, noteKey, title, titleReading, titleMeaning, author, url, publishedAt, thumbnailURL, bodyPath, charCount, uniqueChars, initialPercent, currentPercent, isPaid, fetchedAt |
| `Sentence` | articleID, index, text, reading, meaning, audioState |
| `KnownCharacter` | character, firstSeenAt, sourceArticleID, count |
| `WordTap` | word, reading, meaning, articleID, tappedAt |
| `ExposureEvent` | articleID, shownAt, dismissedAt, clicked, surface(floating/menubar) |
| `DailyStat` | date, sentencesRead, newChars, topCategory, floatingsShown |
| `SourcePack` | category, hashtag, seedCreators (번들 JSON) |

- 본문 원문은 DB가 아니라 `Application Support/QuickNihongo/articles/{hash}.html`에 저장(0700/0600). DB에는 경로·해시만.
- 3줄 파생값(`titleReading`, `titleMeaning`, `Sentence.reading/meaning`)은 수집 후 온디바이스로 생성해 캐시한다.
- 캐시: 피드 30분, 글 7일, 최대 200편/30일. 사용자가 "캐시 비우기" 가능.

## 10. 아키텍처
```
QuickNihongo.app (SwiftUI, macOS 26)
├─ App: 온보딩·피드·본문·도감·설정·메뉴바·플로팅(NSPanel)
├─ QuickNihongoCore (SPM)
│  ├─ NoteSource / NoteURLParser
│  ├─ NoteClient (RSS, HTML, queue, cache, backoff)
│  ├─ ArticleExtractor (SwiftSoup, 소스별 selector)
│  ├─ SentenceSplitter (NLTokenizer + fallback)
│  ├─ FuriganaEngine (CFStringTokenizer + 보정 사전)
│  ├─ KanaHangulTranscriber (가나→한글 대응표 + 장음/촉음/조사 규칙)
│  ├─ TranslationService (Translation framework, ja→ko, 캐시)
│  ├─ ReadingModel (고유 글자 커버리지)
│  ├─ SpeechService (AVSpeechSynthesizer, ja-JP, 배속)
│  ├─ ExposureScheduler (간격·조용한 시간·집중 모드·중복 방지)
│  └─ Persistence (SwiftData 모델·마이그레이션)
└─ Resources: Assets.xcassets(아이콘), Localizable.xcstrings(en/ko)
```
- 의존성: `SwiftSoup`(MIT, HTML 파싱) 1개. RSS는 `XMLParser`.
- 프로젝트 생성: **XcodeGen**(`project.yml`). 번들ID `com.borasarang.QuickNihongo`.
- 플로팅은 `NSPanel`(nonactivating, .floating, .canJoinAllSpaces) + `NSAnimationContext` 슬라이드. 포커스 비탈취.
- 메뉴바는 `MenuBarExtra(.window)` 또는 `NSStatusItem` + popover. 배지 없음.
- QuickTalk 재사용: `SpeechCatalog` 참고. LLM 기능은 2차. v1 뜻은 시스템 Translation.

## 11. 기능 요구사항
### P0 기반
- XcodeGen 프로젝트, `QuickNihongoCore`, 앱/메뉴바 아이콘, DebugLogger(계약), en/ko String Catalog, 설정 저장, 빌드 스크립트.
- 메뉴바 상주, 메인 창, 설정 창(시스템 UI 규칙).

### P1 수집
- 카테고리별 note 소스 팩, URL 추가, RSS/해시태그 파싱.
- 30분 주기 확인, 단일 큐·1.5초 간격·캐시·백오프.
- 제목·본문 저장, 3줄 파생값 생성(발음/뜻), 오프라인 표시.
- 상태: 로딩 스켈레톤, 빈 소스, 네트워크 오류·재시도, 레이트리밋 안내.

### P2 노출 (핵심)
- 플로팅 패널: 설정 간격, 최신 미읽음 1건, 같은 글 반복 방지.
- 제목 3줄, 자동 1회 읽기(0.7×), 유지 시간 프로그레스, 호버 시 일시정지.
- 클릭 → 메인 창 + 해당 본문. 닫기/일시정지 즉시 반영.
- 메뉴바: 다음 소식, 지금 하나 보기, 30분 쉬기, 앱 열기/설정/종료.
- 조용한 시간(기본 22:00–08:00), 집중 모드/전체 화면/배터리 절약에서 건너뛰기.
- 알림 센터·배지·알림음 사용 안 함.

### P3 본문·도감
- 문장별 3줄, 후리가나 토글, TTS 0.7/0.85/1.0, 현재 문장 하이라이트.
- 단어 탭 → 3줄 카드(일본어/발음/뜻), 듣기, 단어장 저장.
- 재생·단어 탭 시 글자 자동 기록, 새 글자 토스트(점수 없음).
- 5% 미터, 히라가나 46자, 만난 한자, 통계 3종.
- 원문 링크·작성자 표시.

### P4 마감
- 온보딩 노출 리듬 단계, 권한/첫 실행 안내.
- 접근성(VoiceOver, reduce motion, 대비), 키보드 탐색.
- 따라읽기 녹음(선택, 파형만, 점수 없음).
- GitHub Releases, README/랜딩 en/ko.

## 12. i18n·접근성
- UI 문자열 전부 `en`/`ko` String Catalog. 일본어 콘텐츠는 번역하지 않음.
- 플로팅은 VoiceOver 알림 대신 사용자가 열 때만 읽기. reduce motion 시 슬라이드 대신 페이드.
- 본문 17pt 이상, 대비 4.5:1, 후리가나 ruby, 포커스 링.

## 13. 성능 예산
- Cold start ≤1.5s, 메모리 ≤300MB, 60fps.
- 플로팅 표시 ≤100ms(캐시된 글), 슬라이드 250ms.
- 피드 첫 화면: 캐시 ≤400ms, 네트워크 ≤1.2s. 본문 열기 ≤150ms.
- TTS 시작 ≤300ms. 발음 생성 ≤20ms/문장(로컬).
- 초과 시 WARN + `bd create --label perf` 또는 `docs/TODO.md` 1줄.

## 14. 에러 코드 (`E-MACOS-{CATEGORY}-{NUM4}`)
| 범위 | 용도 | 예 |
|---|---|---|
| NET-0001~ | RSS/HTML/네트워크/레이트리밋/오프라인 | `E-MACOS-NET-0001` 소스 요청 실패 |
| CACHE-0101~ | 캐시 읽기/쓰기/무효화 | `E-MACOS-CACHE-0101` 본문 캐시 손상 |
| RENDER-0201~ | HTML 파싱/본문 추출 실패 | `E-MACOS-RENDER-0201` 본문 셀렉터 불일치 |
| AUDIO-0301~ | TTS/음성 없음 | `E-MACOS-AUDIO-0301` ja-JP 음성 없음 |
| EXP-0401~ | 스케줄러/패널/조용한 시간 | `E-MACOS-EXP-0401` 플로팅 패널 생성 실패 |
| MODEL-0501~ | 번역 언어팩/모델 | `E-MACOS-MODEL-0501` ja→ko 언어팩 없음 |
| STORE-0601~ | SwiftData/파일 저장 | `E-MACOS-STORE-0601` 저장 실패 |

- 사용자 문구는 String Catalog, 로그에만 코드. `[INFO] [NOTE]`/`[ERROR] E-...` 규약.

## 15. 빌드·검증
- `xcodegen generate` → `xcodebuild -project QuickNihongo.xcodeproj -scheme QuickNihongo -configuration Debug -destination 'platform=macOS' -derivedDataPath build build`
- `swift test`(Core), smoke/unit 예산 준수. DebugPanel `[ERROR]` 0건.
- 목업 승인 후 구현. 실기 캡처 1장을 목업과 비교.

## 16. 단계·TODO
| 단계 | TODO | 내용 | 완료 기준 |
|---|---|---|---|
| P0 | T-001 (qn-uq0) | 프로젝트 골격·아이콘·로거·i18n | 빌드/실행, ERROR 0 |
| 계획 | T-002 (qn-8bj) | PLAN v0.3·목업 7종 | 목업 승인 |
| P1 | T-003 | 소스·수집·3줄 파생·캐시 | 카테고리 글 제목·본문 저장 |
| P2 | T-004 | 플로팅·메뉴바·스케줄러 | 30분/12초 실기 확인 |
| P3 | T-005 | 본문·단어·도감·5% 미터 | 한 글 3줄 완독 |
| P4 | T-006 | 온보딩 리듬·접근성·릴리스 | DoD 통과 |

- MVP는 P0~P3. UI 확인은 단계당 1~2회, 2배 초과 시 중단 보고.

## 17. 리스크 & 롤백
| 리스크 | 영향 | 대응 |
|---|---|---|
| 플로팅이 방해됨 | 앱 삭제 | 기본 30분/12초, 조용한 시간, 즉시 일시정지, 자동 읽기 끄기 |
| 한국어 발음 오표기 | 학습 오류 | 대응표+보정 사전, 단어 탭 발음 우선, 신고/수정 |
| note HTML/RSS 구조 변경 | 수집 실패 | 소스별 어댑터 + 원문 열기 폴백 + 로그 |
| 레이트리밋/차단 | 새로고침 실패 | 1.5s 큐·캐시·백오프·수동 재시도 |
| ja→ko 언어팩 미설치 | 뜻 없음 | 안내 + 영어 폴백/문장 번역 |
| 유료/멤버십 글 | 전문 표시 불가 | 미리보기 + note 링크 |
| SwiftData 마이그레이션 | 데이터 손실 | 스키마 버전·백업·비파괴 마이그레이션 |
| QuickTalk 복사 코드 드리프트 | 유지보수 부담 | 출처·버전 기록, 최소 모듈만 |

- 롤백: 단계 착수 전 커밋/태그 `pre-{작업}`. 실패 시 revert 우선. 캐시는 언제든 재생성 가능.

## 18. 완료 기준 (MVP)
- [ ] 설정 카테고리의 note 글 제목·본문이 주기적으로 저장되고 목록에 3줄로 뜬다.
- [ ] 30분마다 플로팅이 뜨고, 제목을 자동 1회 읽고, 12초 뒤 사라진다.
- [ ] 메뉴바에서 다음 소식·지금 보기·일시정지가 동작하고 배지가 없다.
- [ ] 클릭하면 해당 글 본문이 열리고 문장별 3줄로 읽힌다.
- [ ] 단어 탭 → 3줄 카드, 재생·탭 시 글자가 자동 기록된다.
- [ ] 5% 미터와 도감 통계 3종이 갱신된다.
- [ ] en/ko 키 누락 0, ERROR 0, smoke+unit 통과, 빌드 성공.
- [ ] 공식 RSS+공개 HTML만 사용하고 내부 API/검색을 호출하지 않는다.
- [ ] `.agent/SESSION.md`·TODO·CHANGELOG 최신, bd close.

## 19. 목업·승인
- 경로: `docs/mockups/feed-reader/index.html` (review)
- 화면: `01-onboarding`, `02-feed`, `03-reader`, `04-collection`, `05-menubar`, `06-floating`, `07-settings`
- 뷰포트 1280×800, en/ko, light/dark, `?state`, `?clean=1`, 외부 요청 0회
- 승인 후 `status: approved` + tag `design-quiet-exposure-v1`. 이후 수정은 v2.
