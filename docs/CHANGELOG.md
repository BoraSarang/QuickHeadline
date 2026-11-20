# CHANGELOG.md
> 형식: Keep a Changelog 축약. 최신 항목이 위.
> 각 항목: platform 태그 + error_code(해당 시) + perf/cache 영향 1줄.

## [Unreleased]
### Added
- macos 번역 프로바이더 — 설정 → 읽기 → 번역에서 Apple 온디바이스·Ollama(로컬)·OpenAI 호환(원격)을 추가·편집·선택. 모델 목록 불러오기, 연결 테스트, 짧은 문장 확인 지원. API 키는 `secrets.json`(0600)에만 저장
- macos 설정 별도 창 — SwiftUI `Settings` scene(⌘,)으로 분리. 메인 창의 설정 섹션을 없애고 사이드바·메뉴바·리더·피드에서 설정 창을 연다. 페이지 선택은 `AppModel.settingsPage`로 공유
- macos `build_and_run.sh` — debug/release 빌드 → `~/Applications/QuickNihongo.app` 설치 → 실행, `build`/`test` 서브커맨드
- macos T-001~T-005 앱 구현 — `QuickNihongoCore` SPM(모델·가나→한글·후리가나·문장 분리·RSS·본문 추출·번역·저장소) + SwiftUI 앱(메뉴바·피드·리더·글자 도감·설정 6페이지·온보딩)
- macos 플로팅 노출 — 비활성 NSPanel, 30분/12초 기본, 520ms 인·320ms 아웃, 코너 4곳, 호버 시 유지 시간 정지, 자동 읽기 1회(0.7×)
- macos 조용한 기본값 — 조용한 시간, 집중 모드(선택), 전체 화면(선택), 저전력(선택), 잠금, 일시정지(30분 스누즈) 지원
- macos 글자 기록 — 재생·단어 탭 시 자동 기록, 고유 글자 커버리지 5% 미터, 히라가나 46자·한자·단어장·최근 7일
- macos i18n — `Resources/Localizable.xcstrings` 370키 en/ko, `Scripts/make-strings.py` 누락 시 실패, CFBundleLocalizations en/ko
- macos 아이콘 — `Scripts/make-icons.swift`로 あ 마크 AppIcon 10슬롯 + 메뉴바 template PNG 생성
- macos 문서·빌드 — README en/ko, LICENSE(MIT), `Scripts/build.sh`, `.env.example`
- macos T-000 공통 규칙 부트스트랩 — AGENTS.local.md, docs 구조(PLAN/DESIGN/TODO/CHANGELOG/DEBUGLOGGER), .gitignore, .env.example, bd 초기화(prefix `qn`)
- macos T-002 PLAN v0.2 — 제품 정의, note.com 소스 정책(공식 RSS+공개 HTML), 읽기 % 정의(고유 글자 커버리지), 아키텍처, P0~P4, 에러 코드, 리스크
- macos T-002 목업 L2 — `docs/mockups/feed-reader/` 온보딩·피드·리더·도감, en/ko, light/dark, 상태 전환 (status: review)
- macos T-002 PLAN v0.3 — 노출 중심 재구성: 플로팅 30분/12초, 자동 읽기 1회, 3줄(일본어/한국어 발음/뜻), 가나→한글 발음 규칙, 자동 글자 기록
- macos T-002 목업 v0.3 — `05-menubar`, `06-floating`, `07-settings` 추가, `02-feed` 3줄 뉴스 목록·`03-reader` 문장 3줄·`index` 재작성

### Changed
- macos T-005 뜻 — 기본은 온디바이스 Translation(ja→ko). 설정에서 Ollama·OpenAI 호환을 고르면 같은 파이프라인이 해당 엔진으로 라우팅되고, `data.translations`를 캐시로 쓴다. 엔진을 바꾼 뒤에는 `전체 다시 번역`으로 캐시를 비우고 다시 만든다
- macos T-003 수집 — 해시태그도 공식 RSS(`/hashtag/{tag}/rss`)를 사용하고, `/api/*`·`/search`·HTML 검색 스크래핑은 호출하지 않음
- macos T-005 뜻 — 온디바이스 Translation(ja→ko) 사용, 언어팩 없으면 `뜻 준비 중` 유지 후 준비되면 자동 채움
- macos T-002 리더 3단계(듣기/같이/혼자) 제거 — 3줄 + 재생 + 단어 탭으로 단순화
- macos T-002 피드 카드 → 3줄 행, "읽었어요" → 재생·단어 탭 시 자동 기록
- macos T-002 목업 리뷰 반영 — 피드 오늘의 문장 1줄, 리더 소스 배지 인라인, 도감 2열(좌: 가나+한자 / 우: 글자 상세+5% 미터), 다크 모드 목바 렌더 수정

### Fixed
- macos 사이드바·설정 행 클릭 영역 — 텍스트가 아니라 행 전체를 클릭해도 선택되도록 `contentShape` 적용(섹션·카테고리·설정, 설정 페이지 목록)
- macos T-001 Core Text 루비 주석 크래시 수정 — `passRetained` 후 생성 직후 release
- macos T-004 플로팅 표시 전 `hasOnboarded` 가드 추가, 설정 저장 시 수집 타이머가 매번 리셋되지 않도록 간격 변경 감지
- macos T-005 단어 탭 글자 기록 중복 호출 제거, 전체 화면 판정 좌표계(NSScreen ↔ CGWindow) 변환
- macos T-001 빌드 경고 정리 — `onChange` 2-param, `let parts`, Combine import, 미사용 변수

### Perf / Cache
- PERF: 앱 cold start 목표 ≤1.5s · 메모리 ≤300MB (rules/budgets.json), 빌드/테스트만 검증
- CACHE: 본문 캐시 `Application Support/QuickNihongo/articles/`, 번역 메모리 캐시, RSS ETag 조건부 요청
- TEST: `swift test` 41개 통과, `xcodebuild` Debug BUILD SUCCEEDED (경고 0)
