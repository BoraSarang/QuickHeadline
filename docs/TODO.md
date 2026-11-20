# TODO.md
> 제품 백로그(릴리스 단위). 실행 원장은 bd issue다.
> 작업을 시작하면 T-번호 옆에 bd ID를 적는다.

## 진행 중
- [ ] T-009 macos 언어별 번역 라우팅·플로팅 언어 방식 — 콘텐츠 언어마다 프로바이더·모델 배정, 플로팅 로테이션/무작위. 코드·테스트(88개)·Debug 빌드·README/CHANGELOG 완료. 남은 일: 설정 화면에서 언어별 선택, 플로팅 로테이션/무작위 실제 확인 · bd: qn-5ft
- [ ] T-006 macos 릴리스 준비 — Release 빌드·ZIP·체크섬·`docs/RELEASE.md` 완료. 남은 일: Git 원격, Developer ID 서명·공증, GitHub Releases 게시 · bd: qn-9h4
- [ ] T-008 macos QuickHeadline 전환 P6~P7 — 자동 검증 완료(Release 빌드, `swift test` 77, Edge 캐시 재사용·비우기, 영어 3줄 데이터, 번역 펌프 재시도, NPR 본문 재추출). 남은 일: 화면 스모크(언어 전환·영어 3줄·Edge 폴백 토스트)와 영어 pending 백필(앱이 백그라운드에서 계속 처리) · bd: qn-1rt

## 완료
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
