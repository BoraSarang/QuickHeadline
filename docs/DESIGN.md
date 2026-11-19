# DESIGN.md — QuickNihongo 디자인 시스템
> 언어: 한국어
> `impeccable` 호환: 프로젝트 루트 `DESIGN.md`는 이 파일(`docs/DESIGN.md`)을 가리키는 심링크다.

## 1. design_profile
- **custom** — 자체 디자인 토큰을 정의하고 일관성만 검증. 시스템 UI(설정·디버그 패널·권한 요청)는 프로필과 무관하게 native 규칙을 따른다.

## 2. 플랫폼별 가이드
- macOS: 시스템 UI는 HIG 준수, 구현은 `swiftui-expert-skill`, macOS 전용 화면 검토 시 `macos-app-design` 참고
- 커스텀 영역: 아래 토큰이 정본. 임의 색·간격 하드코딩 금지.

## 3. 토큰 (custom)
> 상태: **목업 review** — `docs/mockups/feed-reader/` 기준. 사용자 승인 시 v1로 고정한다.
> 분위기: 아이콘의 빨간 あ + 종이/잉크. 공부 앱이 아니라 조용한 읽기 앱.

### 3.1 색상
| 토큰 | Light | Dark | 용도 |
|---|---|---|---|
| `bg` | `#F7F5F2` | `#0F1420` | 화면 배경(따뜻한 종이) |
| `surface` | `#FFFFFF` | `#18202F` | 카드·패널 |
| `surface2` | `#F0EDE8` | `#202A3C` | 보조 표면·입력 |
| `text` | `#1B2230` | `#F2F3F7` | 본문(잉크) |
| `textMuted` | `#6B7280` | `#9AA3B5` | 보조 |
| `line` | `#E5E0D8` | `#2A3548` | 구분선 |
| `accent` | `#F2453D` | `#FF5A52` | 주요 액션·읽기 % |
| `accentInk` | `#FFFFFF` | `#1B0A09` | accent 위 글자 |
| `jade` | `#2FA48A` | `#45C3A6` | 읽음·진행 |
| `gold` | `#D99A00` | `#F5B84B` | 새로 모은 글자 |
| `danger` | `#D93A32` | `#FF6B63` | 파괴적 액션 |

- 접근성: 본문 대비 4.5:1 이상. 시스템 컬러는 설정창·권한 화면에서 우선.

### 3.2 타이포그래피
| 역할 | 크기/행간 | 굵기 | 용도 |
|---|---|---|---|
| display | 28/34 | semibold | 온보딩·큰 제목 |
| title | 20/26 | semibold | 섹션 제목 |
| body | 17/26 | regular | UI 본문 (최소 13pt) |
| caption | 12/16 | regular | 보조 정보 |
| jp-reading | 30/52 | regular | 리더 문장 (일본어) |
| jp-furigana | 12/14 | regular | 후리가나 ruby |

- UI: SF Pro, 일본어: Hiragino Sans / 시스템 일본어 폰트. 표시 계층은 3단을 넘지 않는다.

### 3.3 간격·모서리·elevation
- 간격: 4pt 스케일 (`4, 8, 12, 16, 24, 32`)
- 모서리: `sm 6` / `md 10` / `lg 16` / `xl 22`(문장 카드)
- elevation: 0(평면) / 1(카드) / 2(시트) / 3(모달) — 그림자보다 표면색 차이 우선
- 창: 1280×800 논리 크기, 사이드바 240pt, 리더 본문 최대 680pt.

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
