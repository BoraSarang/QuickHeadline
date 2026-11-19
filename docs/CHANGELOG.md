# CHANGELOG.md
> 형식: Keep a Changelog 축약. 최신 항목이 위.
> 각 항목: platform 태그 + error_code(해당 시) + perf/cache 영향 1줄.

## [Unreleased]
### Added
- macos T-000 공통 규칙 부트스트랩 — AGENTS.local.md, docs 구조(PLAN/DESIGN/TODO/CHANGELOG/DEBUGLOGGER), .gitignore, .env.example, bd 초기화(prefix `qn`)
- macos T-002 PLAN v0.2 — 제품 정의, note.com 소스 정책(공식 RSS+공개 HTML), 읽기 % 정의(고유 글자 커버리지), 아키텍처, P0~P4, 에러 코드, 리스크
- macos T-002 목업 L2 — `docs/mockups/feed-reader/` 온보딩·피드·리더·도감, en/ko, light/dark, 상태 전환 (status: review)
- macos T-002 PLAN v0.3 — 노출 중심 재구성: 플로팅 30분/12초, 자동 읽기 1회, 3줄(일본어/한국어 발음/뜻), 가나→한글 발음 규칙, 자동 글자 기록
- macos T-002 목업 v0.3 — `05-menubar`, `06-floating`, `07-settings` 추가, `02-feed` 3줄 뉴스 목록·`03-reader` 문장 3줄·`index` 재작성

### Changed
- macos T-002 리더 3단계(듣기/같이/혼자) 제거 — 3줄 + 재생 + 단어 탭으로 단순화
- macos T-002 피드 카드 → 3줄 행, "읽었어요" → 재생·단어 탭 시 자동 기록
- macos T-002 목업 리뷰 반영 — 피드 오늘의 문장 1줄, 리더 소스 배지 인라인, 도감 2열(좌: 가나+한자 / 우: 글자 상세+5% 미터), 다크 모드 목바 렌더 수정

### Fixed
- 없음

### Perf / Cache
- PERF: 해당 없음 (코드 미작성)
- CACHE: 해당 없음
