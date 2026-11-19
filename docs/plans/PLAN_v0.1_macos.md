# PLAN_v0.1_macos.md
> 생성일: 2026-11-19 | 플랫폼: macos | 작성자: AI 에이전트 (사용자 요청)

## 1. 목표 (1줄)
QuickNihongo macOS 앱의 초기 골격(프로젝트 구조·로깅·i18n·빌드 게이트)을 세우고, 제품 기능은 사용자 정의 후 T-001에서 확정한다.

## 2. 범위
- 플랫폼: macos
- 기술 스택: SwiftUI (+ 필요 시 AppKit 브리징) — macOS 네이티브, 시스템 UI는 native 규칙
- design_profile: custom
- 지원 언어: en(기본) + ko (앱 UI·README·랜딩)
- 이번에 하지 않는 것: 제품 기능 구현, 화면 목업 승인 전 UI 확정, 스토어 배포(영구 금지)

## 3. 문서 위치
- PLAN: 본 문서
- TODO: `docs/TODO.md` T-001 등록
- DESIGN: `docs/DESIGN.md` (토큰은 첫 목업 승인 시 확정)
- 목업: `docs/mockups/{feature}/` (L2, HTML만 커밋, 승인 후 고정)
- API: `docs/api/` (해당 시)

## 4. 성능 예산
- `rules/budgets.json` 기본값: macOS cold start ≤1.5s, memory ≤300MB
- override 없음

## 5. 에러 코드
- 사용할 에러 코드 범위: `E-MACOS-{CATEGORY}-0001~`

## 6. 빌드 & 검증 계획
- 빌드: `./build_and_run.sh debug macos` (없으면 `xcodebuild` 표준 명령)
- 테스트: smoke → unit (예산 smoke ≤10s, unit ≤60s)
- DebugPanel 검증 항목: ERROR 0건, PERF/CACHE 수치 기록

## 7. 리스크 & 롤백
| 리스크 | 영향 | 대응 |
|---|---|---|
| 제품 정의 미확정 상태에서 UI 선행 | 재작업 | 토큰·화면은 목업 승인 후 구현 |
| Xcode 프로젝트 생성 방식 미정 | 빌드 게이트 지연 | T-001에서 생성 방식(.xcodeproj vs SPM) 확정 |

- 롤백: 착수 전 커밋 또는 태그 `pre-{작업명}` 생성. 실패 시 revert 우선.

## 8. 완료 기준 (Acceptance)
- [ ] 앱이 빌드되고 실행된다 (빈 창 또는 최소 화면)
- [ ] DebugLogger가 계약(`docs/DEBUGLOGGER.md`)대로 동작하고 `[ERROR]` 0건
- [ ] en/ko 리소스 키 누락 0
- [ ] `docs/TODO.md`·`docs/CHANGELOG.md`·`.agent/SESSION.md` 갱신, bd close

## 9. 예외 규칙 (있으면)
- 없음. [HARD] 충돌 시 `rules/hard.md` §10에 따라 중단·보고.
