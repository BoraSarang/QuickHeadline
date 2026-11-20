# TODO.md
> 제품 백로그(릴리스 단위). 실행 원장은 bd issue다.
> 작업을 시작하면 T-번호 옆에 bd ID를 적는다.

## 진행 중
- [ ] T-006 macos 릴리스 준비 — GitHub Releases(원격 없음), Developer ID 서명·공증, 스모크 체크리스트 · bd: qn-9h4

## 완료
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
