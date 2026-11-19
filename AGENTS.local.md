# AGENTS.local.md — QuickNihongo 프로젝트별 확장 규칙
> 위치: `/Users/lee/Documents/Apps/QuickNihongo/AGENTS.local.md`
> 로드: 전역 `opencode.json`의 `instructions: ["AGENTS.local.md"]` 브리지가 자동 로드한다. 공통 규칙은 복사하지 않는다.

## 1. 프로젝트 정보
- **프로젝트 경로**: `/Users/lee/Documents/Apps/QuickNihongo`
- **프로젝트명**: QuickNihongo
- **플랫폼**: macos
- **기술 스택**: SwiftUI (+ 필요 시 AppKit 브리징)
- **선정 이유**: macOS 네이티브 앱으로 SwiftUI 우선 구현, 시스템 UI는 native 규칙 준수
- **design_profile**: custom — 자체 디자인 시스템을 `docs/DESIGN.md`에 정의
- **배포 채널**: GitHub Releases 또는 직접 설치만 — **모든 앱 스토어 배포 금지** (`rules/hard.md` §11)
- **라이선스**: MIT + 무료 (기본)
- **지원 언어**: en(기본) + ko — 앱 UI·README·랜딩 모두 동일 (`rules/i18n.md`)
- **작업 모드 기본값**: 정식
- **세션 모드**: bd — workspace: `.beads/` (project-local Dolt DB, prefix `qn`)
- **목업 기본 수준**: L2 (L1/L3는 PLAN에 사유 기록, `rules/design/mockup.md`)

## 2. 번들ID / 앱 ID
- macOS bundleIdentifier: `com.borasarang.QuickNihongo` (변경 시 파괴적 변경 가드 적용)

## 3. 성능 예산 Override (필요 시)
- 없음 — `rules/budgets.json` 기본값 우선 (macOS cold start ≤1.5s, memory ≤300MB)
- 컨텍스트 예산 override 없음

## 4. 프로젝트 특화 예외 규칙
- 없음

## 5. 디자인 토큰 (custom 프로필)
- 색/폰트/간격 토큰은 `docs/DESIGN.md`가 정본. 루트 `DESIGN.md`는 이 파일의 심링크.
- 제품 정의(PRD)는 `docs/PRODUCT.md`가 필요해질 때(impeccable 사용 시) 생성하고 루트에 심링크.
