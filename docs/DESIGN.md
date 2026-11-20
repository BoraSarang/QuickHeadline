# DESIGN.md — QuickHeadline 디자인 시스템
> 언어: 한국어
> `impeccable` 호환: 프로젝트 루트 `DESIGN.md`는 이 파일(`docs/DESIGN.md`)을 가리키는 심링크다.

## 1. design_profile
- **custom** — 자체 디자인 토큰을 정의하고 일관성만 검증. 시스템 UI(설정·디버그 패널·권한 요청)는 프로필과 무관하게 native 규칙을 따른다.

## 2. 플랫폼별 가이드
- macOS: 시스템 UI는 HIG 준수, 구현은 `swiftui-expert-skill`, macOS 전용 화면 검토 시 `macos-app-design` 참고
- 커스텀 영역: 아래 토큰이 정본. 임의 색·간격 하드코딩 금지.

## 3. 토큰 (custom)
> 상태: **v1 고정 (2026-11-19)** — v0.3 목업 사용자 확인 후 구현에 반영. 토큰 변경은 CHANGELOG에 기록한다.
> 분위기: 아이콘의 빨간 あ + 종이/잉크. 공부 앱이 아니라 **조용한 노출·읽기 앱**.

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
| jp-title | 30/44 | semibold | 글 제목·플로팅 제목 (일본어) |
| jp-body | 20/34 | regular | 리더 문장 (일본어) |
| jp-furigana | 12/14 | regular | 후리가나 ruby |
| pron | 13/19 | semibold | 한국어 발음 (jade) |
| meaning | 13.5/20 | regular | 뜻 (textSoft) |

- UI: SF Pro, 일본어: Hiragino Sans / 시스템 일본어 폰트. 표시 계층은 3단을 넘지 않는다.
- **로마자는 표시하지 않는다.** 읽기는 항상 히라가나(후리가나)와 한국어 발음으로만 보여준다.

### 3.3 3줄 읽기 단위 (제품의 기본)
```
일본어     京都で、ひとり旅            (19–30pt, semibold, 잉크)
발음       쿄-토데, 히토리타비          (13–15pt, semibold, jade)
뜻         교토에서, 혼자 여행          (13.5–15pt, regular, textSoft)
```
- 목록 16/11.5/12.5, 본문 20/12.5/13.5, 제목 30/15/15, 플로팅 25/13.5/14.
- 후리가나는 1줄 위에만. `?no-furigana`/설정에서 숨겨도 3줄 수는 유지.
- 도감의 가나 46자도 로마자가 아니라 한국어 읽기(아·카·사…)로 표기한다.
- 새 글자 표시: `gold` 반투명 밑줄(58% 지점). 점수·빨간 경고 아님.
- 발음은 장음 `-`, 촉음 받침, 조사 は→와/へ→에/を→오. `PLAN_v0.3` §4.1.

### 3.4 플로팅·메뉴바
| 요소 | 값 |
|---|---|
| 플로팅 폭 | 438pt, 우측 40pt, 상단 64pt |
| 플로팅 표면 | surface 92% + blur 34, radius 20, shadow 0 34 90 |
| 유지 바 | 4pt, accent→#FF8A6E, 12초 |
| 메뉴바 아이콘 | 21×18, accent 배경, あ 흰색 |
| 메뉴바 팝오버 | 336pt, radius 15, 우측 168pt |
| 슬라이드 인 | 520ms, cubic-bezier(.22,1,.36,1), +26pt에서 |
| 슬라이드 아웃 | 320ms ease-in, +20pt로 |

### 3.5 간격·모서리·elevation
- 간격: 4pt 스케일 (`4, 8, 12, 16, 24, 32`)
- 모서리: `sm 6` / `md 10` / `lg 16` / `xl 22`(문장 카드)
- elevation: 0(평면) / 1(카드) / 2(시트) / 3(모달) — 그림자보다 표면색 차이 우선
- 창: 1280×800 논리 크기, 피드 사이드바 240pt, 본문 레일 64pt + 본문 최대 700pt + 우측 레일 280pt.

## 4. 상태
- hover / focus / pressed / disabled: 각 1줄로 명시(토큰 확정 시)
- loading: 스켈레톤 우선. 300ms 미만 로드는 스피너를 띄우지 않는다
- empty: 무엇이 없는지 + 다음 행동 1개
- error: 원인 1줄 + 재시도/대안 1개. 에러코드는 로그에만, UI에는 사용자 문구

## 5. 모션
- duration: `150ms`(상태) / `250ms`(전환) / `520ms`(플로팅 진입) / `320ms`(플로팅 퇴장)
- easing: 진입 `cubic-bezier(.22,1,.36,1)`, 퇴장 `ease-in`
- 플로팅은 이동 + 페이드. `reduce motion`에서는 페이드만.
- 자동 읽기 중에는 파형/링을 천천히. 깜빡임·바운스 금지.

## 6. 시스템 UI (프로필 무관 native)
- 설정창, 디버그 패널, 권한 요청 화면은 macOS 표준 컨트롤·문구를 따른다.

## 7. 접근성 최소선
- 본문 대비 4.5:1, 큰 텍스트 3:1
- 입력 대체 수단(키보드·음성)과 포커스 링
- 텍스트 크기 조절 시 레이아웃 깨짐 없음

## 8. 목업
- 위치: `docs/mockups/{feature}/` (HTML만 커밋)
- v0.3: `docs/mockups/feed-reader/` — onboarding·feed·reader·collection·menubar·floating·settings
- 미리보기: 필요 시 `preview/` (gitignore), 승인본 1장만 `approved/`
- 수준: L2 (기본)
- 승인: `approved` (v0.3 목업 8종, 2026-11-19) — 구현은 `App/Design/QNTheme.swift`가 이 토큰을 따른다.
