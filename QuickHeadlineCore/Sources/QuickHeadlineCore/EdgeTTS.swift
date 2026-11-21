import Foundation
import CryptoKit
import Darwin

/// Microsoft Edge 신경망 음성(edge-tts CLI) 지원.
/// QuickTalk의 구현을 참고하되, QuickHeadline은 문장 단위 MP3를 캐시한다.
public enum EdgeTTS {
    public static let japaneseVoice = "ja-JP-NanamiNeural"
    public static let englishVoice = "en-US-AriaNeural"

    public struct Voice: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
        public let language: String
        public let korean: String

        public init(id: String, name: String, language: String, korean: String) {
            self.id = id
            self.name = name
            self.language = language
            self.korean = korean
        }

        public var displayName: String { "\(name) · \(korean)" }
    }

    public static let voices: [Voice] = [
        Voice(id: "ja-JP-NanamiNeural", name: "Nanami", language: "ja-JP", korean: "일본어 여성"),
        Voice(id: "ja-JP-KeitaNeural", name: "Keita", language: "ja-JP", korean: "일본어 남성"),
        Voice(id: "en-US-AriaNeural", name: "Aria", language: "en-US", korean: "영어 여성"),
        Voice(id: "en-US-GuyNeural", name: "Guy", language: "en-US", korean: "영어 남성"),
        Voice(id: "en-GB-SoniaNeural", name: "Sonia", language: "en-GB", korean: "영국 영어 여성")
    ]

    public static func voices(for language: ContentLanguage) -> [Voice] {
        let prefix = language == .japanese ? "ja" : "en"
        return voices.filter { $0.language.lowercased().hasPrefix(prefix) }
    }

    public static func defaultVoice(for language: ContentLanguage) -> String {
        language == .japanese ? japaneseVoice : englishVoice
    }

    /// Finder에서 띄운 앱은 PATH가 최소라 절대 경로로 찾는다.
    public static func binaryPath() -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.venvs/edge-tts/bin/edge-tts",
            "\(home)/.local/bin/edge-tts",
            "/opt/homebrew/bin/edge-tts",
            "/usr/local/bin/edge-tts",
            "/usr/bin/edge-tts"
        ]
        guard let hit = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return nil
        }
        return URL(fileURLWithPath: hit)
    }

    public static var isInstalled: Bool { binaryPath() != nil }

    /// 0.8 / 1.0 / 1.2 배속 → -20% / 0% / +20%.
    public static func ratePercent(_ rate: Double) -> Int {
        let percent = (rate - 1.0) * 100
        let clamped = min(max(percent, -50), 50)
        return Int((clamped / 5).rounded()) * 5
    }

    public static func rateArgument(_ percent: Int) -> String {
        "\(percent >= 0 ? "+" : "")\(percent)%"
    }

    public static func arguments(text: String, voice: String, ratePercent: Int, outputPath: String) -> [String] {
        ["--voice", voice,
         "--text", text,
         "--rate=\(rateArgument(ratePercent))",
         "--no-progress",
         "--write-media", outputPath]
    }

    public static func cacheKey(text: String, voice: String, ratePercent: Int) -> String {
        let raw = "\(voice)|\(ratePercent)|\(text)"
        let digest = SHA256.hash(data: Data(raw.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

public enum EdgeTTSError: Error, LocalizedError, Sendable {
    case notInstalled
    case emptyText
    case processFailed(String)
    case cacheFailed(String)
    case timeout

    public var errorDescription: String? {
        switch self {
        case .notInstalled: return "edge-tts가 설치되어 있지 않아요."
        case .emptyText: return "읽을 문장이 비어 있어요."
        case .processFailed(let message): return "Edge TTS 합성에 실패했어요. \(message)"
        case .cacheFailed(let message): return "음성 캐시를 저장하지 못했어요. \(message)"
        case .timeout: return "Edge TTS 응답이 없어요."
        }
    }

    public var code: String {
        switch self {
        case .notInstalled: return "E-MACOS-AUDIO-0101"
        case .emptyText: return "E-MACOS-AUDIO-0102"
        case .processFailed: return "E-MACOS-AUDIO-0103"
        case .cacheFailed: return "E-MACOS-AUDIO-0104"
        case .timeout: return "E-MACOS-AUDIO-0105"
        }
    }
}

/// 합성 프로세스의 종료·타임아웃이 동시에 도착해도 한 번만 결과를 확정한다.
private final class ProcessOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var claimed = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if claimed { return false }
        claimed = true
        return true
    }
}

public struct EdgeTTSCacheInfo: Sendable, Equatable {
    public let fileCount: Int
    public let bytes: Int64

    public init(fileCount: Int, bytes: Int64) {
        self.fileCount = fileCount
        self.bytes = bytes
    }

    public var megabytes: Double { Double(bytes) / 1_048_576 }
    public var isEmpty: Bool { fileCount == 0 }
}

/// `Application Support/QuickHeadline/tts`의 MP3 캐시를 조회·정리한다.
public enum EdgeTTSCache {
    /// 200MB를 넘으면 오래된 파일부터 지운다.
    public static let maxBytes: Int64 = 200 * 1024 * 1024

    public static func directory() -> URL? {
        guard let base = try? QNPaths.appSupport() else { return nil }
        return base.appendingPathComponent("tts", isDirectory: true)
    }

    public static func info() -> EdgeTTSCacheInfo {
        guard let dir = directory(),
              let files = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
              ) else {
            return EdgeTTSCacheInfo(fileCount: 0, bytes: 0)
        }
        var count = 0
        var bytes: Int64 = 0
        for file in files where file.pathExtension.lowercased() == "mp3" {
            count += 1
            bytes += Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return EdgeTTSCacheInfo(fileCount: count, bytes: bytes)
    }

    @discardableResult
    public static func clear() -> Bool {
        guard let dir = directory() else { return false }
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return false }
        var ok = true
        for file in files where file.pathExtension.lowercased() == "mp3" {
            do { try fm.removeItem(at: file) } catch { ok = false }
        }
        return ok
    }

    public static func pruneIfNeeded(maxBytes: Int64 = maxBytes) {
        guard let dir = directory(),
              let files = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
              ) else { return }
        let entries = files.compactMap { file -> (url: URL, size: Int64, date: Date)? in
            guard file.pathExtension.lowercased() == "mp3" else { return nil }
            let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            return (file, Int64(values?.fileSize ?? 0), values?.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(Int64(0)) { $0 + $1.size }
        guard total > maxBytes else { return }
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            guard total > maxBytes else { break }
            if (try? FileManager.default.removeItem(at: entry.url)) != nil {
                total -= entry.size
            }
        }
    }
}

/// 문장 MP3를 `Application Support/QuickHeadline/tts`에 캐시한다.
/// 같은 목소리·배속·문장은 다시 합성하지 않는다.
public actor EdgeTTSClient {
    public static let shared = EdgeTTSClient()

    private let fileManager = FileManager.default
    private var inFlight: [String: Task<URL, Error>] = [:]

    public init() {}

    public func cacheDirectory() throws -> URL {
        let dir = try QNPaths.appSupport().appendingPathComponent("tts", isDirectory: true)
        try fileManager.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return dir
    }

    public nonisolated func cachedURL(text: String, voice: String, ratePercent: Int) -> URL? {
        guard let dir = try? QNPaths.appSupport().appendingPathComponent("tts", isDirectory: true) else {
            return nil
        }
        let key = EdgeTTS.cacheKey(text: text, voice: voice, ratePercent: ratePercent)
        let url = dir.appendingPathComponent(key).appendingPathExtension("mp3")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    @discardableResult
    public func synthesize(text: String, voice: String, ratePercent: Int) async throws -> URL {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { throw EdgeTTSError.emptyText }
        let dir = try cacheDirectory()
        let key = EdgeTTS.cacheKey(text: clean, voice: voice, ratePercent: ratePercent)
        let target = dir.appendingPathComponent(key).appendingPathExtension("mp3")
        if fileManager.fileExists(atPath: target.path) { return target }

        if let running = inFlight[key] { return try await running.value }

        let task = Task<URL, Error> {
            try await Self.run(text: clean, voice: voice, ratePercent: ratePercent, target: target)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        do {
            return try await task.value
        } catch {
            try? fileManager.removeItem(at: target)
            throw error
        }
    }

    public func prefetch(texts: [String], voice: String, ratePercent: Int, limit: Int = 8) async {
        guard EdgeTTS.isInstalled else { return }
        for text in texts.prefix(max(0, limit)) {
            if Task.isCancelled { return }
            _ = try? await synthesize(text: text, voice: voice, ratePercent: ratePercent)
        }
        if Task.isCancelled { return }
        EdgeTTSCache.pruneIfNeeded()
    }

    private nonisolated static func run(
        text: String,
        voice: String,
        ratePercent: Int,
        target: URL
    ) async throws -> URL {
        guard let binary = EdgeTTS.binaryPath() else { throw EdgeTTSError.notInstalled }
        let temporary = target.deletingLastPathComponent()
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp3")

        let result = await withCheckedContinuation { (continuation: CheckedContinuation<Result<Void, EdgeTTSError>, Never>) in
            let process = Process()
            process.executableURL = binary
            process.arguments = EdgeTTS.arguments(
                text: text,
                voice: voice,
                ratePercent: ratePercent,
                outputPath: temporary.path
            )
            let errorPipe = Pipe()
            process.standardError = errorPipe
            process.standardOutput = FileHandle.nullDevice
            let once = ProcessOnce()
            let finish: (Result<Void, EdgeTTSError>) -> Void = { outcome in
                guard once.claim() else { return }
                continuation.resume(returning: outcome)
            }
            process.terminationHandler = { finished in
                let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
                if finished.terminationStatus == 0 {
                    finish(.success(()))
                } else {
                    let raw = String(data: data, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let message = raw.isEmpty ? "exit \(finished.terminationStatus)" : String(raw.prefix(200))
                    finish(.failure(.processFailed(message)))
                }
            }
            do {
                try process.run()
            } catch {
                finish(.failure(.processFailed(error.localizedDescription)))
                return
            }
            // Edge 서비스가 응답하지 않으면 웹소켓이 열린 채로 영원히 기다릴 수 있다.
            // 15초 뒤 프로세스를 끝내고 실패로 확정해 다음 재생이 막히지 않게 한다.
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 15) {
                guard process.isRunning else { return }
                process.terminate()
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) {
                    if process.isRunning {
                        kill(process.processIdentifier, SIGKILL)
                    }
                }
                finish(.failure(.timeout))
            }
        }

        switch result {
        case .failure(let error):
            try? FileManager.default.removeItem(at: temporary)
            throw error
        case .success:
            let size = (try? FileManager.default.attributesOfItem(atPath: temporary.path)[.size] as? Int) ?? 0
            guard size > 0 else {
                try? FileManager.default.removeItem(at: temporary)
                throw EdgeTTSError.processFailed("빈 파일")
            }
            do {
                if FileManager.default.fileExists(atPath: target.path) {
                    try FileManager.default.removeItem(at: target)
                }
                try FileManager.default.moveItem(at: temporary, to: target)
                return target
            } catch {
                try? FileManager.default.removeItem(at: temporary)
                throw EdgeTTSError.cacheFailed(error.localizedDescription)
            }
        }
    }
}
