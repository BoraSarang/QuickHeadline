# PLAN_v0.4_macos.md — QuickHeadline 전환
> 생성일: 2026-11-20 | 상태: **제안 · 사용자 승인 대기** | 플랫폼: macos
> 이전 계획: `PLAN_v0.3_macos.md` (일본어 단일)
> 요청 원문: "프로젝트 이름, 폴더를 QuickHeadline으로 변경. 일본어만 하는 게 아니라 일본어 영어 두 개를 지원. TTS는 엣지 온라인 이것도 QuickTalk에 있으니 참고."
> 참고 문서: `/Users/lee/Documents/AGENTS/docs/QuickNihongo.md` (모델·번역 프롬프트·TTS 캐시·영어 소스)

## 1. 목표 (1줄)
**QuickNihongo를 QuickHeadline으로 개명하고, 일본어·영어 두 콘텐츠 언어를 같은 읽기 흐름에서 지원하며, TTS를 Edge 온라인 음성 + 로컬 MP3 캐시로 확장한다.**

## 2. 제품 원칙 (유지)
1. **노출이 제품이다.** 메인 창은 보관함, 중심은 플로팅 카드.
2. **공부 앱이 아니라 읽기 앱.** 진도·시험·스트릭·강요 알림 없음.
3. **일본어도 영어도 3줄.** 일본어: 일본어 / 한국어 발음 / 뜻. 영어: 영어 / 핵심 단어 뜻 / 한국어 뜻. 로마자·IPA는 표시하지 않는다.
4. **포커스를 빼앗지 않는다.** 알림 센터·배지·알림음 없음.
5. **로컬 우선.** 계정·서버·텔레메트리 없음. 단, Edge TTS와 원격 번역 프로바이더는 사용자가 켠 경우에만 텍스트를 전송한다.
6. **원문 표시.** 원문 링크·작성자·출처를 항상 남긴다. 본문·음성은 개인 열람용 로컬 캐시만.

## 3. 이름 변경 범위 (인벤토리)
### 3.1 반드시 변경
| 대상 | 현재 | 변경 후 |
|---|---|---|
| 프로젝트 폴더 | `/Users/lee/Documents/Apps/QuickNihongo` | `/Users/lee/Documents/Apps/QuickHeadline` |
| 앱 타깃·제품 | `QuickNihongo` | `QuickHeadline` |
| 코어 SPM | `QuickNihongoCore` | `QuickHeadlineCore` |
| Xcode 프로젝트 | `QuickNihongo.xcodeproj` (생성물) | `QuickHeadline.xcodeproj` |
| 번들 ID | `com.borasarang.QuickNihongo` | `com.borasarang.QuickHeadline` |
| 표시 이름 | `QuickNihongo` | `QuickHeadline` |
| 앱 진입점 | `App/QuickNihongoApp.swift` | `App/QuickHeadlineApp.swift` |
| Application Support | `.../QuickNihongo/` | `.../QuickHeadline/` |
| 캐시 | (없음) | `.../Application Support/QuickHeadline/tts/` (MP3, 200MB prune) |
| UserDefaults 키 | `qn.settings.v2`, `qn.translation.providers.v1`, `qn.nextExposureAt` | `qh.settings.v3`, `qh.translation.providers.v1`, `qh.nextExposureAt` |
| User-Agent | `QuickNihongo/{version}` | `QuickHeadline/{version}` |
| 로그·UI 문자열 | `QuickNihongo ...` | `QuickHeadline ...` |
| 빌드 스크립트 | `QuickNihongo` 경로·스킴 | `QuickHeadline` |
| 문서 | README en/ko, AGENTS.local.md, SESSION, DESIGN, TODO, CHANGELOG | 새 이름 + 변경 이력 |

### 3.2 코드에서 이름이 나오는 곳 (grep 기준)
- `project.yml`, `QuickNihongoCore/Package.swift`, `App/Info.plist`
- `import QuickNihongoCore` — App 14개 파일
- `App/AppModel.swift` (로그·경로), `App/Services/SystemState.swift` (owner 비교), `App/Views/OnboardingView.swift` (브랜드 텍스트), `App/Views/SettingsScreen.swift` (정보·저장 경로), `App/Design/QNTheme.swift` (주석)
- `Scripts/build.sh`, `build_and_run.sh`, `.gitignore`
- `README.md`, `docs/DESIGN.md`, `docs/CHANGELOG.md`, `docs/TODO.md`, `docs/plans/*`, `AGENTS.local.md`, `.agent/SESSION.md`
- `.beads/` — **이슈 prefix `qn`은 유지**한다(기존 이슈 ID 보존). DB는 폴더와 함께 이동하며 `metadata.json`에 절대경로가 없어 안전.

**반드시 함께 바꿔야 하는 런타임 3종 세트:**
1. `QuickNihongoApp.swift`의 `WindowGroup("QuickNihongo", id: "main")` — 창 제목.
2. `AppModel.activateMainWindow()`의 `$0.title == "QuickNihongo"` — 메인 창 찾기.
3. `SystemState.swift`의 `owner == "QuickNihongo"` — 전체 화면에서 자기 창 제외.
하나만 바꾸면 설정 창이 메인 창으로 열리거나, 전체 화면 위에 플로팅이 뜨는 식으로 조용히 깨진다.

**문자열 카탈로그·테스트 함정:**
- `Scripts/make-strings.py`는 `App`과 `QuickNihongoCore/Sources`를 읽고, `L()` 키의 영어 번역이 없으면 실패한다. 저장 경로·secrets 경로 문구를 바꾸면 `TRANSLATIONS`도 함께 고친다.
- `TranslationProviderTests`가 User-Agent 접두사 `QuickNihongo/`를 검사하므로 이름 변경과 동시에 테스트를 고친다.
- `.gitignore`의 `QuickNihongo.xcodeproj/`를 `QuickHeadline.xcodeproj/`로 바꾸지 않으면 새 생성물이 커밋된다.
- `QN` 접두사(`QNColor`, `QNFont`, `QNPaths`, `QNDate` 등)는 선택 사항. 이번에는 **동작 변경을 줄이기 위해 유지**하고, 별도 정리 커밋에서 다룬다.

### 3.3 유지 (역사 기록)
- `docs/plans/PLAN_v0.1_macos.md`, `PLAN_v0.3_macos.md`, `docs/mockups/feed-reader/*`의 당시 이름·문구.
- 기존 `qn-*` bd 이슈 ID.
- 에러 코드 접두사 `E-MACOS-*` (브랜드와 무관).

### 3.4 이름 변경 절차
1. 실행 중 앱 종료, `git status` clean 확인, `swift test` 기준선 기록.
2. 폴더 이동: `mv /Users/lee/Documents/Apps/QuickNihongo /Users/lee/Documents/Apps/QuickHeadline`.
3. 세션 작업 디렉터리를 새 경로로 이동(`session_move`).
4. 내부 이름 일괄 변경: `git mv`로 `QuickNihongoCore` → `QuickHeadlineCore`, `QuickNihongoApp.swift` → `QuickHeadlineApp.swift`.
5. `project.yml`·`Package.swift`·`Info.plist`·스크립트·import·문자열 갱신.
6. `xcodegen generate`로 `.xcodeproj` 재생성, 기존 생성물 삭제.
7. 빌드·테스트·실행. 새 번들 ID라 포커스 권한은 다시 요청된다.
8. 이전 앱 `~/Applications/QuickNihongo.app`은 **삭제하지 않고** 롤백용으로 남긴다(사용자 확인 후 정리).

## 4. 콘텐츠 언어 모델
### 4.1 `ContentLanguage`
```swift
public enum ContentLanguage: String, Codable, CaseIterable, Sendable {
    case japanese = "ja"
    case english  = "en"

    var localeIdentifier: String   // ja-JP / en-US
    var usesFurigana: Bool         // ja only
    var usesCharacterCoverage: Bool// ja only
    var translationSource: String  // ja / en
}
```
- `Article.language`, `Source.language`, `WordTap.language` 추가. 기존 데이터는 디코딩 시 `.japanese` 기본값.
- `AppDataSet.version`을 2로 올린다.
- `AppSettings`:
  - `categories: [String]` — **일본어 카테고리(기존 필드 유지, 마이그레이션 없음)**
  - `englishCategories: [String]` — 기본 `["Travel", "Life", "Culture"]`
  - `selectedLanguage: ContentLanguage` — 기본 `.japanese`
  - `enabledLanguages: [ContentLanguage]` — 기본 `[.japanese, .english]` (UI에서 끌 수 있음)
  - `showGlossary: Bool` — 기본 `true` (영어 핵심 단어 줄)
- 언어별 파생:
  - `AppModel.articles(for:)`, `unreadCount(for:)`, `enabledSources(for:)`, `currentFeedArticles`.
  - 플로팅·자동 읽기·메뉴바는 `selectedLanguage`를 따른다.
  - 글자 도감·읽기 %는 **일본어 전용**. 영어 탭에서는 숨기고 "영어는 문장과 뜻으로 읽어요" 안내.

### 4.2 문장·토큰
- `Sentence.reading`: 일본어는 기존 가나→한글, 영어는 빈 문자열.
- `Sentence.glossary: [GlossaryEntry]` 추가(기본 `[]`). `GlossaryEntry { term, meaning }`.
  - 영어: 문장에서 고른 핵심 단어 1~3개와 한국어 뜻.
  - 일본어: 비어 있음(2줄 발음이 그 역할).
- `Sentence.tokens`: 일본어는 `FuriganaEngine.tokenize`(ja), 영어는 `CFStringTokenizer`/`NLTagger`(en)로 단어 분리. `Token.reading`은 영어에서 surface와 동일.
- `SentenceSplitter.sentences(from:language:limit:)`:
  - `NLTokenizer(.sentence)`는 공통.
  - 일본어는 `containsJapanese` 가드 유지.
  - 영어는 최소 길이·중복 제거만 적용하고, `。！？` 대신 `.?!` 폴백.
- 영어 핵심 단어 선정(`GlossaryBuilder`):
  - `NLTagger`의 lexical class에서 명사·동사·형용사를 우선.
  - 불용어(the, and, of, to, …) 제외, 3글자 이상, 중복 제거.
  - 문장당 최대 3개. 길이·문장 내 위치를 점수로 사용.
  - 번역은 `en→ko` 프로바이더/Apple로 단어별 요청, `data.translations["en|term"]` 캐시.
  - 실패하면 해당 문장의 glossary는 비우고 2줄로 표시(앱이 멈추지 않음).
- `Article.uniqueCharacters`는 영어에서 빈 집합. `ReadingModel.percent`는 영어에서 0.
- `recordCharacters`는 영어에서 글자 기록을 건너뛰고 `sentencesRead`만 증가.
- `MiniDictionary`는 일본어 전용. 영어 단어 탭은 glossary·번역 캐시를 우선 사용하고, 없으면 `en→ko`로 조회해 `WordTap.language = .english`로 저장.

**선행 조건 — 저장 포맷부터 안전하게:**
- 현재 `JSONStore.load`는 디코딩 실패 시 `data.json`을 `data.corrupt-*.json`으로 옮기고 빈 데이터로 시작한다. 필수 필드를 하나만 추가해도 기존 사용자가 "새 설치"처럼 보인다.
- 따라서 `language` 추가 전에 `Article`·`Source`·`WordTap`·`AppSettings`에 `decodeIfPresent` 기반 커스텀 디코딩을 넣고, `AppDataSet.version`을 2로 올린다.
- 디코딩 실패 시 조용히 리셋하지 말고 `lastError`/로그에 남긴다. 구 데이터는 절대 삭제하지 않는다.

### 4.3 표시
| 언어 | 1줄 | 2줄 | 3줄 |
|---|---|---|---|
| 일본어 | 일본어(후리가나 선택) | 한국어 발음 | 한국어 뜻 |
| 영어 | 영어 | 핵심 단어 뜻 (`avalanche 눈사태 · slope 비탈`) | 한국어 뜻 |

- `RubyText`는 영어에서 일반 `Text`로 대체(루비 높이·여백 제거).
- 목록·플로팅·리더·단어 칩 모두 동일 규칙. 영어 2줄은 glossary가 준비되지 않으면 `뜻 준비 중`처럼 조용히 대기하고, 준비되면 채운다.
- 영어 제목은 `titleReading`을 비우고 `titleMeaning`만 사용. 제목의 glossary는 1개 핵심 단어만.
- 설정에 `showGlossary`(영어 핵심 단어 표시) 토글을 추가한다. 끄면 영어는 2줄(영어/뜻)로 표시.

## 5. 소스·수집
### 5.1 소스 모델
- `Source.language` 추가.
- `Source.Kind`에 `.feed` 추가(임의 RSS). 기존 `.creator/.magazine/.hashtag/.article`은 note.com 전용.
- `NoteClient` → `FeedClient`로 개명(동작 유지). UA·Accept-Language를 소스 언어에 맞춤.
- `RSSParser`는 현재 RSS `<item>`만 처리한다. Guardian/BBC/NPR은 RSS 2.0이라 1차에는 충분하지만, 임의 피드를 받으므로 **Atom `<entry>`도 지원**한다.
- `SourceURLParser`(신규):
  - note.com URL → 기존 `NoteURLParser` 규칙.
  - `http(s)` + `.rss`/`.xml`/`/feed`/`/rss` → `.feed`.
  - 그 외 `http(s)` → `.article`(단일 글).
  - 호스트별 프리셋(BBC/Guardian/NPR)은 제목·카테고리 자동 제안.

### 5.2 영어 시드 (RSS 실측, 2026-11-20)
| 소스 | RSS | 카테고리 | 상태 |
|---|---|---|---|
| The Guardian Travel | `https://www.theguardian.com/travel/rss` | Travel | 200, 22 items |
| The Guardian Life and style | `https://www.theguardian.com/lifeandstyle/rss` | Life | 200, 46 items |
| The Guardian Culture | `https://www.theguardian.com/culture/rss` | Culture | 200, 64 items |
| BBC News | `https://feeds.bbci.co.uk/news/rss.xml` | News | 200, 34 items |
| BBC Entertainment & Arts | `https://feeds.bbci.co.uk/news/entertainment_and_arts/rss.xml` | Culture | 200, 22 items |
| NPR Culture | `https://feeds.npr.org/1008/rss.xml` | Culture | 200, 10 items |

- **BBC Travel / Culture / Worklife RSS는 404** (실측). 문서의 "BBC Travel/Worklife"를 그대로 쓰려면 섹션 HTML 스크래핑이 필요하다.
- 1차는 위의 **검증된 RSS만** 사용하고, BBC Travel/Worklife는 2차 선택 과제로 둔다.
- 일본어 시드는 기존 note 해시태그 6개 유지.

### 5.3 일반 기사 추출
- `ArticleExtractor`를 note 전용에서 **일반 HTML 추출**로 확장:
  - JSON-LD 허용 타입: `BlogPosting`, `NewsArticle`, `ReportageNewsArticle`, `Article`.
  - 본문 스코프: `<article>` → `<main>` → 전체 문서.
  - 블록: `p`, `h2`, `h3`, `li`, `blockquote`.
  - 노이즈 제거: 링크 밀도 높은 블록, "Related", "More from", "Sign up", "Sponsor", "Share", "Advertisement", 짧은 캡션.
  - 실패 시 RSS `description`/`summary` → `og:description` 순 폴백.
- `RSSParser` 수정:
  - `content:encoded`가 현재 `name` 분리 때문에 매칭되지 않는다 → qualifiedName 보존 또는 `encoded` 처리.
  - `<link>`의 `&amp;` 엔티티 디코딩, `media:content` 썸네일, `dc:creator`.
- 중복 키: `ArticleFactory.noteKey`를 `contentKey(url:)`로 일반화(쿼리 제거, 호스트+경로 해시). BBC의 `?at_medium=RSS...` 제거. 현재 마지막 경로 조각만 쓰므로 다른 사이트에서 같은 slug가 충돌할 수 있다.
- 수집 간격·단일 큐·1.5초·ETag·백오프는 유지하되, note.com과 영어 사이트의 호스트가 다르므로 **호스트별 큐**로 분리한다(한 사이트의 지연이 다른 사이트를 막지 않게).

## 6. TTS — Edge 온라인 + 로컬 캐시
### 6.1 엔진
- `TTSEngine`: `.apple`(기본), `.edge`(온라인).
- `EdgeTTS`(Core, QuickTalk 참고·복사): 목소리 목록, `edge-tts` 실행 파일 탐색(`~/.venvs/edge-tts/bin`, `~/.local/bin`, Homebrew), 인자 생성, 속도 변환.
- 기본 목소리:
  - 일본어 `ja-JP-NanamiNeural` (대안 Keita)
  - 영어 `en-US-AriaNeural` (대안 Guy, Sonia)
- 설정에서 언어별 목소리 1개씩 선택.

### 6.2 캐시
- 위치: `~/Library/Caches/QuickHeadline/TTS/`
- 파일명: `{sha256(text|voice|rate) 앞 16자}-{voice}-{rate}.mp3`
- 키에 **목소리·속도**를 포함해 0.8/1.0/1.2배속이 서로 꼬이지 않게 한다.
- `EdgeTTSCache`: `url(for:)`, `store`, `prune(maxBytes: 100MB, olderThan: 30d)`, `clear`, `size`.
- 캐시는 개인 열람용. 재배포·번들 포함 금지. 설정에 캐시 크기·비우기 표시.

### 6.3 재생
- `EdgeSpeechService`:
  - 문장 큐를 순서대로 합성·재생. 합성 중 `isSpeaking = true`.
  - 재생 시작 시 `onSentenceStarted(sentence, articleID)` 호출 → 기존 글자·통계 기록 유지.
  - 이 콜백은 언어와 무관한 계약이다. Edge 엔진도 같은 큐·같은 콜백·같은 `isSpeaking` 의미를 유지해야 한다.
  - 다음 문장을 백그라운드에서 미리 합성(프리페치).
  - `stop()`은 프로세스 종료·재생 중지·임시 파일 정리.
  - 실패(바이너리 없음·네트워크·캐시 미스) 시 **Apple 음성으로 폴백**하고 토스트 1회.
- `SpeechCoordinator`(App): 설정·언어에 따라 Apple/Edge 선택. 기존 `SpeechService`는 Apple 엔진으로 유지.
- 프리페치:
  - 피드 로드 후 활성 언어 상위 5개 제목.
  - 플로팅 카드 표시 직전 제목 1개.
  - 언어 전환·중지 시 취소.
- `edge-tts` 미설치 시 설정에 설치 안내:
  `python3 -m venv ~/.venvs/edge-tts && ~/.venvs/edge-tts/bin/pip install edge-tts`

### 6.4 설정 UI (읽기 → 음성)
- 엔진: Apple 음성(오프라인) / Edge TTS(온라인).
- 일본어 목소리, 영어 목소리.
- 속도: 0.8× / 1.0× / 1.2× (Edge), Apple은 기존 슬라이더.
- `edge-tts` 상태·경로·미리 듣기.
- 캐시 크기·비우기.
- 안내: "Edge TTS는 문장을 Microsoft 서버로 보내 합성합니다. 한 번 받은 음성은 이 Mac에 캐시됩니다."

## 7. 번역 — 언어별 프롬프트
- `TranslationPrompt.systemPrompt(language:count:)`:
  - 일본어: 제공된 일본어 프롬프트 전문.
  - 영어: 제공된 영어 프롬프트 전문.
  - 배치 API이므로 끝에 "Return only a JSON object: {\"translations\": [...]} ..."를 덧붙인다. 제공 프롬프트의 "Output only the translation, no JSON"과 충돌하지 않도록, **번역문만 배열에 담고 설명·JSON 외 텍스트는 금지**로 명시.
- `TranslationProviderClient.translate(_:language:provider:apiKey:)`.
- `TranslationService`:
  - 세션을 `(source, target)`별로 캐시. `ja→ko`, `en→ko`.
  - `isAvailable(for:)`.
- `AppModel`:
  - `translateTexts(_:language:)`, 캐시 키 `ja|{text}` / `en|{text}`.
  - 영어 glossary는 `en|term` 키로 별도 캐시. 문장 번역과 같은 배치에 섞지 않는다(단어 뜻이 문장 번역에 끼어들지 않게).
  - `translateTitles`, `translatePending`은 글의 언어를 사용.
  - `retranslateAll(language:)` — 언어별 재번역. 설정에서 "일본어 다시 번역" / "영어 다시 번역" / "전체".
  - `testProvider`는 언어 선택 샘플(일본어/영어)로 확인.
- `data.translations`는 원문 텍스트만 키로 쓴다. 언어 접두사를 넣어 한국어 대상이 바뀌어도 캐시가 오염되지 않게 한다.
- 영어 glossary 생성은 문장 번역 후 별도 단계로 실행한다. provider 호출이 2배가 되지 않도록 **문장당 최대 3단어**, 이미 캐시된 단어는 건너뛴다. 원격 API 비용 안내에 포함한다.
- 원격 프로바이더 비용·전송 안내 유지.

## 8. UI 변경
### 8.1 메인 창
- 사이드바 상단에 언어 전환(日本語 / English). 활성 언어에 따라:
  - 새 소식·전체 글·카테고리·개수.
  - 글자 도감은 일본어에서만.
- 피드: 언어별 필터 칩, 빈 상태 문구, 수집 상태.
- 플로팅·메뉴바: 활성 언어의 글만. 메뉴바에 언어 배지.
- 리더: 영어는 발음 줄·후리가나 숨김, 단어 칩은 영어 단어 + 뜻.
- 온보딩: 언어 선택(일본어/영어) → 언어별 카테고리 → 노출 리듬. 기존 사용자는 마이그레이션 후 다시 보지 않음.

### 8.2 설정
- 일반: 저장 경로 `QuickHeadline`, 버전.
- 카테고리: 언어 탭(일본어/영어), 각 카테고리 토글.
- 읽기: 3줄 표시(일본어), 영어 표시 안내, 번역 프로바이더.
- 음성: 엔진·언어별 목소리·속도·Edge 상태·캐시.
- 수집: 소스 언어 필터, 영어 소스 안내.
- 소스: 언어 배지, 추가 시 언어 선택.

### 8.3 목업
- 기존 `docs/mockups/feed-reader/`는 역사 기록. 신규 화면(언어 탭 피드, 영어 리더, 음성 설정)은 `docs/mockups/quickheadline/`에 L2로 3장 추가 후 승인받고 구현한다.

## 9. 데이터·설정 마이그레이션
> **순서 중요:** 이름 변경·언어 필드 추가보다 **저장 포맷 호환성**을 먼저 확보한다. `JSONStore.load`가 디코딩 실패 시 데이터를 `.corrupt`로 옮기고 빈 상태로 시작하는 현재 동작을 그대로 두면, 마이그레이션 실수와 새 설치를 구분할 수 없다.
>
> 1. 모든 신규 필드를 `decodeIfPresent` + 기본값으로 디코딩.
> 2. `AppDataSet.version` 2 저장.
> 3. 그 다음 폴더·번들·경로 이름 변경.
> 4. 마지막에 구 경로·구 도메인 복사.

- `QHPaths`가 `Application Support/QuickHeadline`을 사용.
- 첫 실행 시:
  1. 새 디렉터리가 없고 `Application Support/QuickNihongo`가 있으면 **복사**(이동 아님).
     - `data.json`, `articles/`, `secrets.json` 포함.
  2. 새 UserDefaults 도메인(`com.borasarang.QuickHeadline`)이 비어 있으면 구 도메인(`com.borasarang.QuickNihongo`)에서 읽는다.
     - `qn.settings.v2` → `qh.settings.v3`
     - `qn.translation.providers.v1` → `qh.translation.providers.v1`
     - `qn.nextExposureAt` → `qh.nextExposureAt`
  3. `data.json` version 1 → 2: 모든 글·소스에 `.japanese` 기본값, `WordTap`도 `.japanese`.
  4. 마이그레이션 플래그 `qh.migrated.v1` 저장. 실패 시 새 데이터로 시작하고 로그만 남긴다(구 데이터는 보존).
- 구 앱·구 데이터는 삭제하지 않는다. 사용자가 확인하면 정리.
- 번들 ID 변경으로 포커스 권한·로그인 항목·독 아이콘은 새로 설정된다. README에 명시.

## 10. 단계별 작업
| 단계 | 내용 | 완료 기준 |
|---|---|---|
| P0 저장 호환 | 신규 필드 `decodeIfPresent`, `AppDataSet.version 2`, 손상 시 로그 | 기존 `data.json`·`qn.settings.v2`가 그대로 디코딩됨 |
| P0b 이름 변경 | 폴더·타깃·모듈·번들·경로·문서·스크립트 | `QuickHeadline.app` 빌드·실행, `swift test` 통과, 구 이름 잔존(역사 문서 제외) 0 |
| P1 언어 코어 | `ContentLanguage`, 모델 필드, `GlossaryEntry`, 문장 분리·토큰·글자 기록 분기, 설정 필드 | 기존 일본어 데이터 디코딩·동작 유지, 신규 테스트 통과 |
| P2 영어 수집 | `.feed`, 시드 6개, 일반 추출, RSS 수정, 중복 키 | BBC/Guardian/NPR 실제 글 1편씩 본문·제목·저자·날짜 추출 |
| P3 언어 UI | 사이드바 전환, 피드·리더·플로팅·온보딩·설정 | 일본어 탭 회귀 없음, 영어 탭 읽기·번역·TTS 동작 |
| P4 Edge TTS | 엔진·캐시·재생·프리페치·폴백·설정 | 첫 재생 합성, 두 번째 재생 오프라인 캐시, 폴백 확인 |
| P5 번역 | 언어별 프롬프트·캐시 키·영어 glossary·재번역·테스트 | ja/en 프롬프트가 요청 문서와 일치, 언어별 캐시 분리, 문장당 단어 3개 |
| P6 마이그레이션·문서 | 구 데이터 복사·설정 이전·README·CHANGELOG·TODO·bd·SESSION | 새 설치에서 구 데이터·설정 확인, 문서 en/ko 갱신 |
| P7 QA | 빌드·테스트·실기·스크린샷 | `swift test` 전체, Debug BUILD SUCCEEDED, 스모크 체크리스트 |

## 11. 테스트 계획
- Core 단위:
  - `ContentLanguage`·Article/Source/WordTap 레거시 디코딩 기본값.
  - `SentenceSplitter` ja/en, 영어 최소 길이·중복.
  - `FuriganaEngine.tokenize` ja/en, 영어 reading 비움.
  - `ArticleExtractor` 합성 fixture(Guardian/BBC/NPR 구조), JSON-LD 타입, 노이즈 제거, 폴백.
  - `RSSParser` `content:encoded`, `&amp;` 링크, 썸네일.
  - `SourceURLParser` note/feed/article 판별.
  - `EdgeTTSCache` 키·경로·prune, `EdgeTTS.arguments`·rate 변환, 목소리 기본값.
  - `TranslationPrompt` ja/en 문구, `translate` 언어 라우팅(URLProtocol 스텁).
  - 마이그레이션 fixture(version 1 JSON, 구 설정).
  - 이름 변경: User-Agent 접두사 `QuickHeadline/`, Application Support 경로, 설정 키.
  - 영어: `containsJapanese` 게이트 제거 후 영어 문장이 24개까지 나오는지, 글자 기록이 0인지.
  - `GlossaryBuilder`: 불용어 제외, 문장당 3개, 중복 제거, 캐시 재사용.
- 앱 스모크:
  - 일본어: 3줄·후리가나·글자 도감·플로팅.
  - 영어: 피드·리더 3줄(영어/핵심 단어/뜻)·단어 뜻·번역.
  - Edge: 첫 재생 → 캐시 파일 생성, 앱 재시작/오프라인 → 캐시 재생, `edge-tts` 제거 → Apple 폴백.
  - 설정: 언어별 목소리, 캐시 비우기, 프로바이더 연결 테스트.
- 게이트: `cd QuickHeadlineCore && swift test`, `./build_and_run.sh debug macos`.

## 12. 리스크와 대응
| 리스크 | 영향 | 대응 |
|---|---|---|
| BBC/Guardian/NPR HTML 구조 변경 | 본문 추출 실패 | JSON-LD + `<article>` + 폴백 3단, fixture 테스트, 실패 시 원문 열기 |
| BBC Travel/Worklife RSS 없음 | 문서의 소스 구성과 차이 | 검증된 RSS 6개로 시작, 필요 시 섹션 HTML 2차 |
| Edge TTS 외부 CLI 의존 | 미설치·경로 문제 | 자동 탐색·설정 안내·Apple 폴백 |
| Edge 합성 지연 | 첫 재생 끊김 | 프리페치·캐시·합성 중 상태 표시 |
| 영어 데이터가 글자 도감 오염 | 일본어 학습 지표 왜곡 | 영어는 글자 기록 제외, 언어별 통계 분리 |
| 이름 변경으로 데이터·권한 단절 | 기존 사용자 이탈 | Application Support 복사·UserDefaults 이전·구 앱 보존 |
| 저장 포맷 변경으로 데이터 리셋 | 글이 사라진 것처럼 보임 | `decodeIfPresent`·version 2·손상 백업 보존·로그, 이름 변경보다 먼저 적용 |
| 창 제목·활성화·전체 화면 문자열 불일치 | 설정 창이 메인으로 열림, 전체 화면 위 플로팅 | 3종 세트를 한 커밋에서 변경하고 실기 확인 |
| 번역 프롬프트와 배치 JSON 충돌 | 파싱 실패 | "번역문만" + JSON 스키마 고정, 파싱 폴백·테스트 |
| 원격 번역·Edge 전송 프라이버시 | 사용자 우려 | 설정·README에 전송 대상·시점 명시, 기본 Apple |
| 영어 glossary 품질·비용 | 단어 뜻이 어색하거나 호출 증가 | 명사·동사·형용사만, 문장당 3개, 캐시 우선, 실패 시 2줄 폴백 |
| 영어 문장 분리 품질 | 긴 문장·약어 | NLTokenizer + 최소 길이, 문장 한도 24 |

## 13. 확정 결정 (2026-11-20, 사용자)
| 항목 | 결정 |
|---|---|
| 영어 리더 표시 | **3줄** — 영어 / 핵심 단어 뜻 / 한국어 뜻. glossary는 문장당 최대 3개, 설정에서 끌 수 있음 |
| 영어 소스 | **검증된 RSS 6개만** 1차. BBC Travel/Worklife 섹션 HTML은 2차 |
| 데이터 이전 | **자동 복사** — 구 Application Support·UserDefaults를 1회 복사, 구 데이터 보존 |
| 번들 ID | **변경** — `com.borasarang.QuickHeadline` (포커스 권한 재승인) |
| Edge TTS | **`edge-tts` CLI** — QuickTalk 방식, 미설치 시 안내 + Apple 폴백 |
| 이름 | 폴더·앱·모듈·번들 모두 `QuickHeadline` |
| 지원 언어 | 일본어(기존 3줄) + 영어(신규 3줄) |

## 14. 하지 않는 것
- App Store 등 모든 앱 스토어 배포.
- 계정·동기화·서버·텔레메트리.
- 영어 글자 도감·IPA·로마자 표시.
- 영어 자동 언어 감지(소스에 언어를 명시).
- 유료/멤버십 전문 수집.
- 기존 일본어 3줄·글자 도감·플로팅 동작 변경.
