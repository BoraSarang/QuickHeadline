# PLAN — 프로젝트 리뷰 및 개선 제안 (2026-12-10)

## 가설 3줄 (첫 산출물)
- 아는 것: v0.2.0 릴리스 완료, `main` 클린, 남은 차단 사유는 Developer ID 공증뿐(SESSION 기준).
- 모르는 것: 테스트 커버리지, 모듈 결합도, TODO/bd 백로그의 실제 우선순위와 낡은 항목 여부.
- 다음 확인 1개: TODO·bd ready/blocked·소스 규모/구조를 한 번에 확인해 개선 후보를 근거와 함께 확정한다.

## 변경 1줄
- 코드/docs/릴리스 전 범위 리뷰 후 우선순위별 개선 제안만 제출 (코드 수정 없음).

## 영향 3줄
- 참조 지점: `App/`, `QuickHeadlineCore/`, `docs/TODO.md`, bd `qn-*`, `.github/workflows/`, `Scripts/`.
- 정본 위치: 기능 백로그는 `docs/TODO.md`, 실행 상태는 bd, 본 제안서는 이 파일.
- 예외: 앱 스토어 배포 금지(HARD §11) — 배포 개선안은 GitHub Releases/직접 설치 경로 안에서만 제안.

## 실측 근거 (2026-12-10 재검증)
- `swift test --package-path QuickHeadlineCore` **211개 전부 통과** (오늘 재실행). 테스트 파일 14개 전부 `QuickHeadlineCore/Tests` — App 레이어 테스트 0개.
- Swift 파일 94개·28,461줄. 거대 파일: `App/AppModel.swift` 2,281줄, `App/Views/SettingsScreen.swift` 1,881줄, `App/Views/ReaderView.swift` 1,093줄, `App/Services/SpeechService.swift` 731줄.
- `AppModel`(77~2281행 한 클래스 ObservableObject)에 설정·소스 CRUD·수집 스케줄·번역 펌프·플로팅 노출·음성 재생·단어 탭·업데이트 확인·저장(`saveNow`)이 전부 들어 있음.
- bd in_progress 10건 적체. 다수가 "코드·테스트 완료, 실기 확인 대기" 상태로 수일~수주 정체: `qn-8gq`(P1 TTS 미정지, 11-20 커밋 `0e460f3` 완료·확인 대기), `qn-bj5`(P0 플로팅 크래시, 수정 완료·실사용 확인 대기), `qn-5ft`, `qn-c84`, `qn-rog.1~3`. ready는 epic `qn-1rt`·릴리스 `qn-9h4`뿐.
- `docs/TODO.md` 진행 중 항목(T-017·T-016·T-013·T-011·T-010·T-009·T-008) 대부분 남은 일이 "실기 확인"뿐인데 미완료로 남아 있음. T-008은 진행 중(14행)과 완료 하위 항목(25~30행)에 중복 등재.
- CI는 태그 트리거 릴리스 워크플로 1개뿐(PR 게이트 없음). `release.yml`은 `runs-on: macos-latest`(주석에 macos-26 고정 조건 명시), v0.2.0은 arm64 러너 용량 부족으로 CI 취소→로컬 게시로 대체됨(SESSION). timeout·수동 재실행 트리거 없음.
- 원격에 머지 완료 브랜치 `fix/tts-highlight-hover` 잔존. `build/`·`dist/`·`.build`는 gitignore 적용 확인(추적 파일 없음) — 이건 정상.

## 제안 (우선순위순, 착수 선택 시 bd 이슈 생성)

### P0-1. 실기 확인 대기 이슈 일괄 정리 스프린트 (S, 효과 큼) — ✅ 체크리스트 작성 완료, 사용자 실기 대기 (qn-o4z)
- `qn-8gq`·`qn-bj5`·`qn-5ft`·`qn-c84`·`qn-rog.*`·T-011/T-010의 확인 항목을 1장 체크리스트로 묶어 사용자가 한 번에 확인 → 통과분 일괄 close, 실패분만 실버그로 재오픈.
- 근거: 수정 완료 커밋이 있는데 상태가 in_progress로 남아 신규 착수를 막고 우선순위 신호를 흐림.
- 기대: in_progress 10건 → 실제 작업 중 2~3건으로 정상화. 코드 변경 없이 절차만.

### P0-2. PR CI + 릴리스 워크플로 고정 (S~M) — ✅ 구현 완료, 원격 첫 실행 확인 대기 (qn-jsr)
- PR마다 `swift test` + Debug 빌드 게이트 워크플로 추가(지금은 PR #1~4 전부 로컬 수동 검증으로 머지).
- `release.yml`: `runs-on`을 `macos-26`으로 고정 검토, `timeout-minutes` 추가, `workflow_dispatch` 수동 재실행 허용, Developer ID 시크릿 유무로 서명/공증 단계 자동 분기(인증서 도착 시 즉시 공증 파이프라인 가동).
- 근거: v0.2.0 CI가 러너 용량으로 취소돼 로컬 대체 절차를 탔음(SESSION·RELEASE.md). 재발 방지.

### P1-1. AppModel 분해 (L, 기능 묶음 단위 점진 진행) — ◐ 1차 Core 추출 완료 (qn-sph)
- 한 덩어리 ObservableObject를 책임별 서비스로 분리: 소스 관리 / 수집 스케줄 / 번역 코디네이터 / 플로팅 노출 / 음성 재생 / 영속 저장. 순수 로직(다음 글 선택·진행률·카테고리 집계·노출 스케줄)은 Core로 내려 테스트(`FloatingLanguageRotationTests` 패턴 재사용).
- 근거: 2,281줄 한 클래스 — 어느 한 뷰가 쓰기만 해도 전체 뷰 리렌더, 변경 충돌·리뷰 비용 큼. `SettingsScreen` 1,881줄·`ReaderView` 1,093줄도 하위 View 분리 대상.
- 주의: 대공사 금지 — 기능 묶음마다 분리+테스트 통과를 확인하며 점진 진행.

### P1-2. App 레이어 테스트 공백 메우기 (M, P1-1과 동반) — ◐ Core 테스트 12개 추가, App 레이어 확대 예정 (qn-u39)
- 지금 테스트 211개는 전부 Core. AppModel의 화면 전환 정지(qn-8gq 류), 플로팅 패널 크기 고정(qn-bj5 류) 회귀를 잡을 단위 테스트가 없음.
- 분해된 서비스부터 `@Observable`/프로토콜 경계로 목킹 가능하게 만들고 회귀 테스트를 붙임.

### P2-1. 웹 번역 엔진 신뢰성·투명성 강화 (M) — ✅ 실패·폴백 계측 구현 완료, 실기 확인 대기 (qn-l1b)
- 구글·엣지·파파고 비공식 웹 엔진은 외부 응답 형식 변경에 취약. 계약 스모크(엔진별 짧은 문단 번역 성공 여부)를 앱 시작 시/설정 테스트에 두고, 실패 시 Apple 폴백으로 자동 강등되는 흐름을 카운터(`translation-usage.json`)로 계측.
- 외부 전송 고지는 T-021에서 구현됨 — 엔진별 전송처·보관 기간을 설정 화면에 명시해 둠.

### P2-2. 게임 확장 동결 후 데이터로 결정 (S, 정책) — ☐ bd 등록, 플레이 데이터 대기 (qn-5fx)
- T-017 게임 v0.2 3단계가 진행 중이나 T-013(8모드)도 실기 확인 대기. 새 모드 추가 전에 로비 진입·완주 카운트(로컬 집계)로 실제 플레이율을 보고 계속/중단 판단.

### P2-3. 소스 확장(T-012) 활성화 — 콘텐츠보다 진입장벽 (M) — ☐ bd 등록 (qn-yoa)
- 시드 12개 전부, 사용자 추가 0건(TODO T-012). 소스 추가보다 "내 소스 하나를 어떻게 넣나"의 첫 단계를 온보딩에 넣는 쪽이 먼저. 검증된 note.com·RSS 추천 팩을 원클릭 추가하는 방식 검토.

### P3. 성능 계측 기준선 (S) — ☐ bd 등록, 실측 대기 (qn-nqk)
- `docs/TODO.md` Perf 이슈 "없음"이나 budgets.json 기준(macOS 콜드 스타트 ≤1.5s, 메모리 ≤300MB) 대비 실측 기록이 없음. 콜드 스타트·메모리 1회 실측해 TODO에 박아둠. 측정 없이는 회귀를 못 잡음.

### 정리성 (XS) — ◐ TODO 정리 완료, 원격 브랜치 삭제는 사용자 확인 대기 (qn-es7)
- 원격 `fix/tts-highlight-hover` 브랜치 삭제(머지 완료). TODO T-008 중복 등재 정리.

## 진행 결과 (2026-12-10)
- P0-2·P1-1 핵심·P1-2 일부·P2-1을 구현·검증했다. `swift test` **223개 0실패**, `./Scripts/build.sh Debug` **BUILD SUCCEEDED**.
- 변경분은 브랜치 `chore/review-2026-12-10` 커밋 `03d8708`, [PR #5](https://github.com/BoraSarang/QuickHeadline/pull/5)로 게시.
- P0-1 체크리스트 `docs/plans/SMOKE_CHECK_2026-12-10.md` 작성 — 화면·버튼 판정은 사용자 몫.
- 나머지(P2-2·P2-3·P3)는 제품 판단/실측이 필요해 bd에만 등록하고 동결.

## 다음 행동
- 사용자: ① `SMOKE_CHECK_2026-12-10.md` 실기 확인 → 통과분 close ② 원격 `fix/tts-highlight-hover` 삭제 승인 ③ P2-2 게임 동결·P2-3 소스 온보딩 방향 결정.
- 에이전트: 확인 실패분 수정, App 레이어 테스트 확대, P3 실측값 기록.

