# AGENTS.local.md — QuickHeadline 프로젝트별 확장 규칙
> 위치: `/Users/lee/Documents/Apps/QuickHeadline/AGENTS.local.md`
> 로드: 전역 `opencode.json`의 `instructions: ["AGENTS.local.md"]` 브리지가 자동 로드한다. 공통 규칙은 복사하지 않는다.

## 1. 프로젝트 정보
- **프로젝트 경로**: `/Users/lee/Documents/Apps/QuickHeadline`
- **프로젝트명**: QuickHeadline
- **플랫폼**: macos
- **최소 버전**: macOS 26.0
- **기술 스택**: SwiftUI (+ 필요 시 AppKit 브리징) + `QuickHeadlineCore` SPM + XcodeGen
- **선정 이유**: macOS 네이티브 읽기 앱. SwiftUI 우선, 시스템 UI는 native 규칙 준수
- **design_profile**: custom — 자체 디자인 시스템을 `docs/DESIGN.md`에 정의
- **배포 채널**: GitHub Releases 또는 직접 설치만 — **모든 앱 스토어 배포 금지** (`rules/hard.md` §11)
- **라이선스**: MIT + 무료 (기본)
- **지원 언어**: en(기본) + ko — 앱 UI·README·랜딩 모두 동일 (`rules/i18n.md`)
- **작업 모드 기본값**: 정식
- **세션 모드**: bd — workspace: `.beads/` (project-local Dolt DB, prefix `qn`)
- **목업 기본 수준**: L2 (L1/L3는 PLAN에 사유 기록, `rules/design/mockup.md`)

## 2. 번들ID / 앱 ID
- macOS bundleIdentifier: `com.borasarang.QuickHeadline` (변경 시 파괴적 변경 가드 적용)

## 3. 성능 예산 Override (필요 시)
- 없음 — `rules/budgets.json` 기본값 우선 (macOS cold start ≤1.5s, memory ≤300MB)
- 컨텍스트 예산 override 없음

## 4. 프로젝트 특화 예외 규칙
- **note.com 수집 정책**: 공식 RSS(크리에이터·매거진)와 공개 기사/해시태그 HTML만 사용한다. `/api/*`와 `/search`는 robots.txt Disallow이므로 호출하지 않는다. 요청은 단일 큐·최소 1.5초 간격·캐시 필수.
- **콘텐츠 저작권**: 본문은 로컬 개인 열람용으로만 캐시한다. 전문 재배포·앱 번들 포함 금지, 원문 링크와 작성자 표시. 유료/멤버십 글은 미리보기만.
- **QuickTalk 재사용**: 필요한 모듈만 복사하고 출처·버전을 `docs/CHANGELOG.md` 또는 코드 주석에 기록한다. 로컬 SPM 의존으로 묶지 않는다.
- **아이콘 자산**: `QuickHeadline_Icons.zip`의 AppIcon light/dark + menubar template을 사용한다. 메뉴바는 template 이미지로 다크/라이트 자동 대응.

## 5. 디자인 토큰 (custom 프로필)
- 색/폰트/간격 토큰은 `docs/DESIGN.md`가 정본. 루트 `DESIGN.md`는 이 파일의 심링크.
- 제품 정의(PRD)는 `docs/PRODUCT.md`가 필요해질 때(impeccable 사용 시) 생성하고 루트에 심링크.
