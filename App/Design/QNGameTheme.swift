import SwiftUI

/// Fixed palette for the separate game window.
///
/// The game window keeps the same night-and-washi look in light and dark
/// appearance, so these colours are deliberately not dynamic. The reading app
/// keeps using `QNColor`; only the game window uses this palette.
enum QNGameColor {
    static let night = Color(hex: 0x0B0E1B)
    static let nightSoft = Color(hex: 0x151B31)
    static let nightLine = Color(hex: 0x2A3150)
    static let paper = Color(hex: 0xF8F1E1)
    static let paperShade = Color(hex: 0xEDE1C9)
    static let paperLine = Color(hex: 0xD9C9A9)
    static let ink = Color(hex: 0x232A3D)
    static let inkSoft = Color(hex: 0x4A5168)
    static let inkMuted = Color(hex: 0x7A8094)
    static let inkFaint = Color(hex: 0x9B9CAA)
    static let vermilion = Color(hex: 0xD4483C)
    static let gold = Color(hex: 0xD9A84E)
    static let jade = Color(hex: 0x2E8C77)
    static let mist = Color(hex: 0xA8B2CC)
    static let card = Color(hex: 0xFFFBEF)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Patterns

/// 青海波 — overlapping fans along the bottom edge of the window.
struct SeigaihaBand: View {
    var color: Color = QNGameColor.gold
    var radius: CGFloat = 30
    var lineWidth: CGFloat = 1

    var body: some View {
        Canvas { context, size in
            let step = radius * 2
            var y = size.height
            var row = 0
            while y > -radius {
                let offset = row.isMultiple(of: 2) ? 0 : radius
                var x = offset - step
                while x < size.width + step {
                    for ring in 1...3 {
                        let r = radius * CGFloat(ring) / 3
                        var path = Path()
                        path.addArc(
                            center: CGPoint(x: x, y: y),
                            radius: r,
                            startAngle: .degrees(180),
                            endAngle: .degrees(360),
                            clockwise: false
                        )
                        context.stroke(path, with: .color(color), lineWidth: lineWidth)
                    }
                    x += step
                }
                y -= radius
                row += 1
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

/// 七宝 — interlocking circles, used as a faint night-sky lattice.
struct ShippoPattern: View {
    var color: Color
    var radius: CGFloat = 34

    var body: some View {
        Canvas { context, size in
            let step = radius * 2
            let columns = Int(size.width / step) + 2
            let rows = Int(size.height / step) + 2
            for row in 0...rows {
                for column in 0...columns {
                    let x = CGFloat(column) * step + (row.isMultiple(of: 2) ? 0 : radius)
                    let y = CGFloat(row) * step
                    var path = Path()
                    path.addEllipse(
                        in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    )
                    context.stroke(path, with: .color(color), lineWidth: 0.8)
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

/// Warm washi sheet with fibre grain and a few soft stains.
struct WashiPaper: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [QNGameColor.paper, QNGameColor.paperShade],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Canvas { context, size in
                var rng = SplitMix64(seed: 0x51A7_0F1B)
                for _ in 0..<260 {
                    let x = CGFloat.random(in: -10...(size.width + 10), using: &rng)
                    let y = CGFloat.random(in: 0...max(1, size.height), using: &rng)
                    let length = CGFloat.random(in: 6...34, using: &rng)
                    let rise = CGFloat.random(in: -1.2...1.2, using: &rng)
                    let alpha = Double.random(in: 0.012...0.032, using: &rng)
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + length, y: y + rise))
                    context.stroke(
                        path,
                        with: .color(QNGameColor.ink.opacity(alpha)),
                        lineWidth: 0.6
                    )
                }
                for _ in 0..<10 {
                    let x = CGFloat.random(in: 0...max(1, size.width), using: &rng)
                    let y = CGFloat.random(in: 0...max(1, size.height), using: &rng)
                    let r = CGFloat.random(in: 40...120, using: &rng)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                        with: .color(QNGameColor.ink.opacity(0.012))
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Slow gold motes over the night background.
struct Fireflies: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    private let spots: [(x: CGFloat, y: CGFloat, radius: CGFloat, delay: Double)] = [
        (0.10, 0.20, 2.2, 0.0),
        (0.87, 0.14, 1.6, 0.7),
        (0.79, 0.74, 2.4, 1.4),
        (0.07, 0.66, 1.8, 2.1),
        (0.61, 0.90, 1.4, 2.8),
        (0.35, 0.07, 1.5, 3.5),
    ]

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(spots.enumerated()), id: \.offset) { _, spot in
                Circle()
                    .fill(QNGameColor.gold)
                    .frame(width: spot.radius * 2, height: spot.radius * 2)
                    .blur(radius: spot.radius)
                    .opacity(drift ? 0.5 : 0.16)
                    .position(
                        x: proxy.size.width * spot.x,
                        y: proxy.size.height * spot.y
                    )
                    .animation(
                        reduceMotion
                            ? nil
                            : .easeInOut(duration: 4 + spot.delay)
                                .repeatForever(autoreverses: true)
                                .delay(spot.delay),
                        value: drift
                    )
            }
        }
        .allowsHitTesting(false)
        .onAppear { drift = true }
    }
}

// MARK: - Pieces

/// Vermilion seal used as the game window's mark.
struct HankoStamp: View {
    var text: String
    var size: CGFloat = 46
    var color: Color = QNGameColor.vermilion

    var body: some View {
        VStack(spacing: size * 0.02) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, character in
                Text(String(character))
                    .font(.system(size: size * 0.34, weight: .bold, design: .serif))
            }
        }
        .foregroundStyle(color)
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.09, style: .continuous)
                .strokeBorder(color, lineWidth: max(1.4, size * 0.05))
        )
        .rotationEffect(.degrees(-4))
        .accessibilityHidden(true)
    }
}

/// Paper panel that holds one round.
struct GameBoardPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                ZStack {
                    WashiPaper()
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(QNGameColor.paperLine, lineWidth: 1)
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(QNGameColor.gold.opacity(0.32), lineWidth: 0.8)
                        .padding(7)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                HankoStamp(text: "遊", size: 150, color: QNGameColor.ink.opacity(0.045))
                    .padding(22)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 28, y: 16)
            .shadow(color: .black.opacity(0.22), radius: 4, y: 2)
    }
}

struct QNGameCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(QNGameColor.card.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(QNGameColor.paperLine, lineWidth: 1)
            )
    }
}

// MARK: - Buttons

struct QNGamePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(QNFont.body(13.5).weight(.semibold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(QNGameColor.vermilion.opacity(configuration.isPressed ? 0.82 : 1))
            )
            .contentShape(Rectangle())
    }
}

struct QNGameSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(QNFont.body(13.5).weight(.medium))
            .foregroundStyle(QNGameColor.ink)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(configuration.isPressed ? QNGameColor.paperShade : QNGameColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(QNGameColor.paperLine, lineWidth: 1)
            )
            .contentShape(Rectangle())
    }
}

// MARK: - Deterministic noise

private struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
