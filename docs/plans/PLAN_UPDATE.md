# PLAN — GitHub Releases 업데이트 확인

> 작성: 2026-12-07 · 브랜치: `feat/update-check` · 가이드: `AGENTS/_workspace/development/guides/macos-app-update.md`

## 변경 1줄
GitHub `releases/latest`를 조회해 새 버전이 있으면 릴리스 노트 시트와 메뉴바 표시로 알리고, `v*.*.*` 태그에서 ZIP 릴리스를 만드는 워크플로를 추가한다. 인앱 자동 설치는 하지 않는다.

## 영향 3줄
- **참조 지점**: `QuickHeadlineCore`의 `ReleaseChecker`/`UpdateState`, `AppModel.updateCheck*`, `SettingsScreen` 일반 페이지, `MenuBarPopoverView` 푸터, `QuickHeadlineApp` 시작 훅, `.github/workflows/release.yml`.
- **정본 위치**: 동작 규칙은 위 가이드, 버전 정본은 `project.yml`의 `MARKETING_VERSION`, 사용자 설정 영속화는 `qh.settings.v3` + `qh.update.checkedAt`.
- **예외 조항**: Developer ID 서명·공증이 없으므로 Sparkle/자동 교체는 제외. 다운로드는 릴리스 페이지를 브라우저로 연다. 실기 판정은 사용자 몫.

## [NEXT]
1. `ReleaseChecker` + `UpdateState`/`UpdateCheckFrequency` 구현.
2. 설정·메뉴바·시트 연결.
3. CI 워크플로 + 릴리스 노트 템플릿.
4. 빌드/테스트 후 사용자 실기 절차 전달.
