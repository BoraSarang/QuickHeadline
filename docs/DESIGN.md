# DESIGN.md — QuickNihongo 디자인 시스템
> 언어: 한국어
> `impeccable` 호환: 프로젝트 루트 `DESIGN.md`는 이 파일(`docs/DESIGN.md`)을 가리키는 심링크다.

## 1. design_profile
- **custom** — 자체 디자인 토큰을 정의하고 일관성만 검증. 시스템 UI(설정·디버그 패널·권한 요청)는 프로필과 무관하게 native 규칙을 따른다.

## 2. 플랫폼별 가이드
- macOS: 시스템 UI는 HIG 준수, 구현은 `swiftui-expert-skill`, macOS 전용 화면 검토 시 `macos-app-design` 참고
- 커스텀 영역: 아래 토큰이 정본. 임의 색·간격 하드코딩 금지.

## 3. 토큰 (custom)
> 상태: **미정** — 첫 화면 목업 승인 시 확정한다(T-001). 확정 전에는 플레이스홀더를 쓰지 않는다.

### 3.1 색상
| 토큰 | Light | Dark | 용도 |
|---|---|---|---|
| `bg` | 미정 | 미정 | 화면 배경 |
| `surface` | 미정 | 미정 | 카드·패널 |
| `text` | 미정 | 미정 | 본문 |
| `textMuted` | 미정 | 미정 | 보조 |
| `accent` | 미정 | 미정 | 주요 액션 |
| `danger` | 미정 | 미정 | 파괴적 액션 |

- 접근성: 본문 대비 4.5:1 이상 유지. 시스템 컬러(`NSColor.labelColor` 등) 우선 검토.

### 3.2 타이포그래피
| 역할 | 크기/행간 | 굵기 | 용도 |
|---|---|---|---|
| display | 미정 | 미정 | 화면 제목 |
| title | 미정 | 미정 | 섹션 제목 |
| body | 미정 | 미정 | 본문 (최소 13pt) |
| caption | 미정 | 미정 | 보조 정보 |

- 표시 계층은 3단을 넘기지 않는다. 시스템 폰트(SF) 우선.

### 3.3 간격·모서리·elevation
- 간격: 4pt 스케일 (`4, 8, 12, 16, 24, 32`)
- 모서리: `sm 6` / `md 10` / `lg 16`
- elevation: 0(평면) / 1(카드) / 2(시트) / 3(모달) — 그림자보다 표면색 차이 우선

## 4. 상태
- hover / focus / pressed / disabled: 각 1줄로 명시(토큰 확정 시)
- loading: 스켈레톤 우선. 300ms 미만 로드는 스피너를 띄우지 않는다
- empty: 무엇이 없는지 + 다음 행동 1개
- error: 원인 1줄 + 재시도/대안 1개. 에러코드는 로그에만, UI에는 사용자 문구

## 5. 모션
- duration: `150ms`(상태) / `250ms`(전환) / `400ms`(화면)
- easing: 진입 `ease-out`, 퇴장 `ease-in`
- `reduce motion` 설정에서는 이동·확대를 페이드로 대체

## 6. 시스템 UI (프로필 무관 native)
- 설정창, 디버그 패널, 권한 요청 화면은 macOS 표준 컨트롤·문구를 따른다.

## 7. 접근성 최소선
- 본문 대비 4.5:1, 큰 텍스트 3:1
- 입력 대체 수단(키보드·음성)과 포커스 링
- 텍스트 크기 조절 시 레이아웃 깨짐 없음

## 8. 목업
- 위치: `docs/mockups/{feature}/` (HTML만 커밋)
- 미리보기: 필요 시 `preview/` (gitignore), 승인본 1장만 `approved/`
- 수준: L2 (기본)
- 승인: `review` | `approved` (tag `design-{feature}-v1`)
