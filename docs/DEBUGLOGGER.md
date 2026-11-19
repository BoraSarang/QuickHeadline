# DEBUGLOGGER.md — 로거 최소 계약 (macOS/Swift)
> 정본: `~/.config/opencode/AGENTS/agent-common/templates/DEBUGLOGGER.template.md`
> 구현은 아래 항목을 생략하지 않는다. 프로토타입 모드에서는 ERROR 경로만 구현해도 된다.

## 1. 레벨
| 레벨 | 용도 |
|---|---|
| `INFO` | 기능 진입·상태 전이 |
| `WARN` | 폴백·재시도·예산 근접 |
| `ERROR` | 실패 경로. 반드시 `code=E-...` 동반 |
| `PERF` | 빌드·실행 성능 수치 |
| `CACHE` | 캐시 히트/미스·무효화 |

## 2. 필드
- `timestamp` (ISO8601)
- `level`
- `feature` (예: `APP`, `SYNC`)
- `code` (ERROR일 때 `E-MACOS-{CATEGORY}-{NUM4}`)
- `message` (한국어 가능)
- `context` (키·토큰·개인정보 제외)

## 3. 마스킹 [HARD]
- 출력 전 `token|key|secret|password|authorization|bearer` 패턴을 `***`로 치환한다.
- DebugPanel 복사 결과에도 동일하게 적용한다.
- 원문을 파일에 남기는 디버그 모드라도 `.gitignore` 대상 경로에만 쓴다.

## 4. Swift 최소 구현
```swift
enum LogLevel: String { case info = "INFO", warn = "WARN", error = "ERROR", perf = "PERF", cache = "CACHE" }

enum DebugLogger {
    static func log(_ level: LogLevel, _ feature: String, _ message: String, code: String? = nil) {
        let suffix = code.map { " code=\($0)" } ?? ""
        print("[\(level.rawValue)] [\(feature)] \(mask(message))\(suffix)")
        // DebugPanel 버퍼에도 append
    }
    private static func mask(_ text: String) -> String { /* 정규식 치환 */ text }
}
```

## 5. DebugPanel
- 레벨 필터, 기능 필터, 여러 줄 선택 + 복사
- `[ERROR]` 0건이 DoD 기본값
- `[PERF]`/`[CACHE]`는 `.agent/SESSION.md`의 환경/PERF 항목에 수치로 기재
