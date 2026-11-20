# QuickHeadline

A quiet Japanese reading companion for the macOS menu bar. Every so often, one
public note.com story appears as a three-line card in the corner of your screen:
Japanese, its Korean reading, and its meaning. It is read aloud once, then slips
away. Open it if you are curious; let it pass if you are not.

No notifications, badges, streaks, scores, or study plans. Reading is the point.

> 한국어 문서는 아래에 이어집니다. [Jump to Korean](#한국어)

## The loop

1. QuickHeadline stays in the menu bar and checks public note.com sources on a
   schedule (30 minutes by default).
2. When something new is available, a non-activating card appears in the corner
   of the screen. The title is shown in three lines — 日本語 / 한국어 발음 / 뜻 —
   and spoken once with the system Japanese voice at 0.7×.
3. Hovering pauses the hold timer. After 12 seconds (configurable) the card
   slides away. Nothing is sent to Notification Center.
4. Clicking the card opens the story in the main window. Furigana sits above the
   kanji, sentences can be replayed, and tapping a word shows its reading and
   meaning. Characters you meet are recorded automatically when you play a story
   or tap a word.
5. The Character book shows unique-character coverage against the 5% meter. 5%
   is a milestone, not a finish line.

Cards are skipped during quiet hours, Focus (optional), full-screen apps (optional),
Low Power Mode (optional), and while the app is paused. Collected stories are never
deleted just because you have not read them.

## Features

- Three lines everywhere: title cards, feed, reader, and word chips use the same
  Japanese / Korean reading / meaning unit. No romaji.
- Readings are generated from a kana → Hangul table: long vowels as `-`,
  geminated consonants as a final consonant, `ん` as `ㄴ`, and particles `は`/`を`
  as `와`/`오`.
- Furigana rendered with Core Text ruby annotations.
- On-device Japanese → Korean meaning translation using Apple's Translation
  framework by default. If the language pack is missing, meanings show a quiet
  pending state. Settings → Reading → Translation can also use a local Ollama
  server or any OpenAI-compatible endpoint for higher-quality contextual
  translation.
- Local-first storage: JSON in Application Support, story bodies cached on disk.
  No account, server, analytics, or telemetry.
- Six settings pages: General, Exposure, Categories, Reading, Collection, Sources.
- Six seeded categories (Travel, Daily life, Food, Essay, Manga · Creative,
  IT · Work) plus custom RSS/story URLs.
- English and Korean UI via a String Catalog. English is the development language.

## Translation providers

Settings (⌘,) → Reading → Translation lists the engines. Apple's on-device
model is the default. Two optional engines can be added:

- **Ollama (local)** — run `ollama serve`, pull a model (`ollama pull qwen2.5`),
  then add a provider with `http://localhost:11434` and the model name. No API key.
- **OpenAI-compatible (remote)** — any server exposing `POST /chat/completions`
  and `GET /models` (OpenAI, OpenRouter, LM Studio, vLLM, …). Enter the base URL
  including `/v1` and an API key.

Click a provider row to make it active, use the sliders button to edit it, and
"Test connection" to verify. "Retranslate all" clears stored meanings and
rebuilds them with the active engine; remote APIs may charge for the requests.

## Requirements

- macOS 26.0 or later (Apple Silicon)
- Xcode 27 or later with the macOS 26 SDK
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- No third-party runtime dependencies

## Build

```sh
./build_and_run.sh debug macos     # Debug build -> ~/Applications -> launch
./build_and_run.sh release macos   # Release build -> ~/Applications -> launch
./build_and_run.sh build macos     # Debug build only
./build_and_run.sh test macos      # Core tests (swift test)

Scripts/build.sh                   # Build into build/ without installing
Scripts/build.sh Release
```

The app is installed at `~/Applications/QuickHeadline.app`.

Or manually:

```sh
xcodegen generate
xcodebuild -project QuickHeadline.xcodeproj -scheme QuickHeadline \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath build build
```

Run the core package tests:

```sh
cd QuickHeadlineCore && swift test
```

Regenerate assets after changing the design:

```sh
swift Scripts/make-icons.swift   # AppIcon + menu bar template PNGs
python3 Scripts/make-strings.py  # Resources/Localizable.xcstrings (fails on missing keys)
```

The icon and strings scripts are deterministic so the asset catalog and the
String Catalog stay in sync with the source.

## Data and privacy

| What | Where |
|---|---|
| Settings | `UserDefaults` key `qn.settings.v2` |
| Stories, character history, word taps | `~/Library/Application Support/QuickHeadline/data.json` |
| Cached story bodies | `~/Library/Application Support/QuickHeadline/articles/` |
| Debug log (in memory) | Settings → General → Debug log, secrets masked |

The app talks only to `note.com`. It does not use accounts, cookies for tracking,
or any third-party service. Story bodies are cached for personal offline reading
only, with the original link and author shown.

### Permissions

- **Focus status** (`NSFocusStatusUsageDescription`): only read when the optional
  "Skip while Focus is on" setting is enabled.
- **Speech**: uses the installed system Japanese voice. Nothing is uploaded.
- **Translation**: defaults to the on-device model. The Japanese ↔ Korean
  language pack may need to be downloaded in System Settings. If you add an
  Ollama or OpenAI-compatible provider, the Japanese text you translate is sent
  to that server; API keys are stored only on this Mac in
  `Application Support/QuickHeadline/secrets.json` (0600).

## Collection policy

QuickHeadline reads only public note.com content:

- Official RSS feeds: creator, magazine, and hashtag feeds.
- Public story HTML for the body, used to derive sentences and readings.
- Never `/api/*` or `/search`; robots.txt disallows them.

Requests go through a single queue with at least 1.5 seconds between calls, use
ETag/conditional requests, cache responses, and back off on errors. Paid and
members-only stories are kept as previews only.

## Project layout

```
App/                     SwiftUI app (design system, views, services, floating panel)
QuickHeadlineCore/        SPM package: models, parsing, kana→Hangul, storage, translation
Resources/               Assets.xcassets, Localizable.xcstrings
Scripts/                 Icon, string catalog, and build scripts
docs/                    PLAN, DESIGN, TODO, CHANGELOG, mockups
project.yml              XcodeGen manifest
```

## License

MIT. See [LICENSE](LICENSE). Not distributed through any app store — GitHub
Releases or a direct install only.

---

## 한국어

macOS 메뉴바에 조용히 머무는 일본어 읽기 앱입니다. 정해진 간격마다 note.com의
공개 글 하나가 화면 구석에 **3줄 카드**로 나타납니다. 일본어, 한국어 발음, 뜻.
한 번 읽어준 뒤 사라집니다. 궁금하면 열고, 아니면 흘려보내면 됩니다.

알림 센터, 배지, 스트릭, 점수, 강제 알림은 없습니다. 읽는 것 자체가 목적입니다.

### 흐름

1. 메뉴바에 상주하며 공개 note.com 소스를 주기적으로 확인합니다(기본 30분).
2. 새 글이 있으면 포커스를 빼앗지 않는 카드가 화면 구석에 나타납니다. 제목이
   `일본어 / 한국어 발음 / 뜻` 3줄로 표시되고, 시스템 일본어 음성으로 0.7×로
   한 번 읽어줍니다.
3. 마우스를 올리면 유지 시간이 멈춥니다. 12초(설정 가능) 뒤 카드가 슬라이드로
   사라집니다. 알림 센터에는 아무것도 남지 않습니다.
4. 카드를 클릭하면 메인 창에서 본문을 엽니다. 한자 위에 후리가나가 붙고, 문장을
   다시 재생할 수 있으며, 단어를 누르면 발음과 뜻을 보여줍니다. 재생하거나 단어를
   누를 때 만난 글자가 자동으로 기록됩니다.
5. 글자 도감에서 고유 글자 커버리지를 5% 미터로 확인합니다. 5%는 성공이지
   결승선이 아닙니다.

조용한 시간, 집중 모드(선택), 전체 화면 앱(선택), 저전력 모드(선택), 일시정지
중에는 카드를 띄우지 않습니다. 읽지 않았다고 모은 글을 삭제하지 않습니다.

### 주요 기능

- 제목 카드·피드·본문·단어 칩까지 모두 같은 3줄 단위를 씁니다. 로마자는 쓰지 않습니다.
- 발음은 가나 → 한글 대응표로 만듭니다. 장음은 `-`, 촉음은 받침, `ん`은 `ㄴ`,
  조사 `は`/`を`는 `와`/`오`로 표기합니다.
- 후리가나는 Core Text 루비 주석으로 렌더링합니다.
- 뜻은 기본적으로 Apple Translation 프레임워크의 온디바이스 일본어 → 한국어 번역을
  사용합니다. 언어팩이 없으면 `뜻 준비 중`으로 표시합니다. 설정 → 읽기 → 번역에서
  로컬 Ollama나 OpenAI 호환 엔드포인트를 골라 문맥 번역을 쓸 수도 있습니다.
- 로컬 우선: Application Support의 JSON과 본문 캐시. 계정·서버·분석·텔레메트리 없음.
- 설정 6개: 일반, 노출, 카테고리, 읽기, 수집, 소스.
- 기본 카테고리 6개(여행, 일상, 음식, 에세이, 만화·창작, IT·일)와 직접 추가한
  RSS/글 주소를 지원합니다.
- 영어·한국어 UI(String Catalog). 개발 언어는 영어입니다.

### 번역 프로바이더

설정(⌘,) → 읽기 → 번역에서 엔진을 고릅니다. 기본값은 Apple 온디바이스 모델입니다.
두 가지를 더 추가할 수 있습니다.

- **Ollama(로컬)** — `ollama serve`를 실행하고 모델을 받은 뒤
  (`ollama pull qwen2.5`), `http://localhost:11434`와 모델 이름으로 프로바이더를
  추가합니다. API 키는 필요 없습니다.
- **OpenAI 호환(원격)** — `POST /chat/completions`와 `GET /models`를 제공하는
  서버(OpenAI, OpenRouter, LM Studio, vLLM 등). `/v1`을 포함한 주소와 API 키를
  넣습니다.

행을 클릭하면 활성 프로바이더가 되고, 슬라이더 버튼으로 편집합니다. `연결 테스트`로
응답을 확인하고, `전체 다시 번역`은 저장된 뜻을 지우고 선택한 엔진으로 다시 만듭니다.
원격 API는 사용량이 청구될 수 있습니다.

### 요구 사항

- macOS 26.0 이상 (Apple Silicon)
- macOS 26 SDK가 포함된 Xcode 27 이상
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- 외부 런타임 의존성 없음

### 빌드

```sh
./build_and_run.sh debug macos     # Debug 빌드 → ~/Applications 설치 → 실행
./build_and_run.sh release macos   # Release 빌드 → ~/Applications 설치 → 실행
./build_and_run.sh build macos     # Debug 빌드만
./build_and_run.sh test macos      # 코어 테스트(swift test)

Scripts/build.sh                   # build/에만 빌드 (설치 없음)
Scripts/build.sh Release
```

앱 설치 위치: `~/Applications/QuickHeadline.app`

코어 테스트:

```sh
cd QuickHeadlineCore && swift test
```

아이콘·문자열 카탈로그 재생성:

```sh
swift Scripts/make-icons.swift
python3 Scripts/make-strings.py
```

`make-strings.py`는 `L("...")` 키를 소스에서 모아 `Localizable.xcstrings`를
만들고, 번역이 빠진 키가 있으면 실패합니다.

### 데이터와 개인정보

| 항목 | 위치 |
|---|---|
| 설정 | `UserDefaults` 키 `qn.settings.v2` |
| 번역 프로바이더 | `UserDefaults` 키 `qn.translation.providers.v1` |
| API 키 | `~/Library/Application Support/QuickHeadline/secrets.json` (0600) |
| 글·글자 기록·단어장 | `~/Library/Application Support/QuickHeadline/data.json` |
| 본문 캐시 | `~/Library/Application Support/QuickHeadline/articles/` |
| 디버그 로그(메모리) | 설정 → 일반 → 디버그 로그, 민감 정보 마스킹 |

앱은 `note.com`에만 접속합니다. 계정·추적 쿠키·제3자 서비스를 쓰지 않습니다.
본문은 개인 열람용으로만 캐시하며 원문 링크와 글쓴이를 함께 표시합니다.

### 권한

- **집중 모드 상태**: "집중 모드가 켜져 있으면 건너뛰기"를 켰을 때만 읽습니다.
- **음성**: 설치된 시스템 일본어 음성을 사용하며 외부로 전송하지 않습니다.
- **번역**: 기본값은 온디바이스 모델입니다. 일본어 ↔ 한국어 언어팩은 시스템 설정에서
  내려받아야 할 수 있습니다. Ollama나 OpenAI 호환 프로바이더를 추가하면 번역할
  일본어 텍스트가 해당 서버로 전송됩니다. API 키는 이 Mac의
  `Application Support/QuickHeadline/secrets.json`(0600)에만 저장합니다.

### 수집 정책

공개 note.com 콘텐츠만 읽습니다.

- 공식 RSS: 크리에이터, 매거진, 해시태그.
- 본문은 공개 기사 HTML에서만 추출합니다.
- `/api/*`와 `/search`는 robots.txt에서 disallow이므로 호출하지 않습니다.

요청은 단일 큐로 최소 1.5초 간격을 지키고, ETag/조건부 요청과 캐시를 사용하며,
오류 시 백오프합니다. 유료·멤버십 글은 미리보기만 저장합니다.

### 라이선스

MIT. [LICENSE](LICENSE) 참고. 어떤 앱 스토어에도 배포하지 않으며 GitHub Releases
또는 직접 설치만 사용합니다.
