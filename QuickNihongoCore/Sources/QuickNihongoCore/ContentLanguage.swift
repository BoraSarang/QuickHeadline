import Foundation

/// 콘텐츠 언어. 소스와 글에 명시하며, 자동 감지하지 않는다.
public enum ContentLanguage: String, Codable, CaseIterable, Sendable, Identifiable {
    case japanese = "ja"
    case english = "en"

    public var id: String { rawValue }

    public var localeIdentifier: String {
        switch self {
        case .japanese: return "ja-JP"
        case .english: return "en-US"
        }
    }

    /// 화면에 그대로 쓰는 짧은 이름. 번역 카탈로그를 거치지 않는다.
    public var shortLabel: String {
        switch self {
        case .japanese: return "日本語"
        case .english: return "English"
        }
    }

    /// 후리가나·가나→한글 발음 줄을 쓰는 언어인지.
    public var usesFurigana: Bool { self == .japanese }

    /// 글자 도감·읽기 커버리지를 쓰는 언어인지.
    public var usesCharacterCoverage: Bool { self == .japanese }

    /// 번역 프로바이더에 넘기는 원문 언어 코드.
    public var translationSourceCode: String { rawValue }
}

/// TTS 엔진 선택. auto는 edge-tts가 설치되어 있으면 Edge, 아니면 Apple.
public enum TTSEngine: String, Codable, CaseIterable, Sendable, Identifiable {
    case automatic
    case apple
    case edge

    public var id: String { rawValue }
}
