import Foundation

/// 플로팅 카드에 띄울 글의 언어를 고른다.
///
/// 사용자가 고른 탭 언어와 무관하게 영어와 일본어를 번갈아 보여준다.
/// 로테이션은 마지막으로 띄운 글의 언어를 기준으로 다음 언어를 정하므로
/// 영어 → 일본어 → 영어 순환이 만들어진다. 무작위는 같은 언어가 연속으로
/// 나오지 않게 다른 언어를 고른다. 켜 둔 언어가 하나뿐이면 그 언어를 쓴다.
public enum FloatingLanguageRotation {
    public static func next(
        after last: ContentLanguage?,
        among languages: [ContentLanguage]
    ) -> ContentLanguage? {
        let ordered = ordered(languages)
        guard let first = ordered.first else { return nil }
        guard ordered.count > 1,
              let last,
              let index = ordered.firstIndex(of: last) else { return first }
        return ordered[(index + 1) % ordered.count]
    }

    public static func choose(
        mode: FloatingLanguageMode,
        after last: ContentLanguage?,
        among languages: [ContentLanguage]
    ) -> ContentLanguage? {
        switch mode {
        case .rotation:
            return next(after: last, among: languages)
        case .random:
            let ordered = ordered(languages)
            guard !ordered.isEmpty else { return nil }
            guard ordered.count > 1,
                  let last,
                  ordered.contains(last) else { return ordered.randomElement() }
            return ordered.filter { $0 != last }.randomElement()
        }
    }

    private static func ordered(_ languages: [ContentLanguage]) -> [ContentLanguage] {
        [ContentLanguage.english, .japanese].filter { languages.contains($0) }
    }
}
