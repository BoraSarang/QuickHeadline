import Foundation

/// 플로팅 카드에 띄울 글의 언어를 고른다.
///
/// 사용자가 고른 탭 언어와 무관하게 영어와 일본어를 번갈아 보여준다.
/// 마지막으로 띄운 글의 언어를 기준으로 다음 언어를 정하므로
/// 영어 → 일본어 → 영어 순환이 만들어진다. 켜 둔 언어가 하나뿐이면
/// 그 언어를 계속 쓴다.
public enum FloatingLanguageRotation {
    public static func next(
        after last: ContentLanguage?,
        among languages: [ContentLanguage]
    ) -> ContentLanguage? {
        let ordered = [ContentLanguage.english, .japanese].filter { languages.contains($0) }
        guard let first = ordered.first else { return nil }
        guard ordered.count > 1,
              let last,
              let index = ordered.firstIndex(of: last) else { return first }
        return ordered[(index + 1) % ordered.count]
    }
}
