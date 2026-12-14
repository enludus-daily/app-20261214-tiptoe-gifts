import SwiftUI

/// 雪明かりの青い夜の家（主の色は夜の群青と雪の白、差し色は窓の灯の黄色。主人公のマフラーだけ赤）
enum Theme {
    // 夜の群青（5 段階：deep / night / dusk / floor / plank）
    static let deep = Color(hex: 0x070C21)
    static let night = Color(hex: 0x0F1A3E)
    static let dusk = Color(hex: 0x1B2A5C)
    static let floor = Color(hex: 0x22336B)
    static let plank = Color(hex: 0x2C3F7C)
    // 雪（3 段階）
    static let snow = Color(hex: 0xF2F6FD)
    static let frost = Color(hex: 0xC9D6EF)
    static let mist = Color(hex: 0x9FB2DA)
    // 灯（窓の黄色・見張りの光）
    static let lamp = Color(hex: 0xFFD66B)
    static let lampDeep = Color(hex: 0xF2A93B)
    static let ember = Color(hex: 0xFF8A3D)
    // 家の中
    static let wood = Color(hex: 0x8A6347)
    static let woodDark = Color(hex: 0x5B3F2E)
    static let quilt = Color(hex: 0x5E78C4)
    static let quiltLight = Color(hex: 0x8DA3E0)
    static let kotatsu = Color(hex: 0xC8714A)
    static let skin = Color(hex: 0xF3D3B5)
    static let pajama = Color(hex: 0x86A6EA)
    static let catFur = Color(hex: 0x3A3F5C)
    static let dogFur = Color(hex: 0xC99C6C)
    static let gift = Color(hex: 0xE0493C)

    /// 見出し（丸い太字：冬の夜の絵本の札）
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    /// 本文
    static func body(_ size: CGFloat, weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .rounded) }
    /// 数字（手数・星）
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }

    // 角丸：小 8・中 14・大 22
    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 22

    /// 夜空の背景（上がいちばん濃い）
    static func nightBackground() -> some View {
        LinearGradient(colors: [deep, night, dusk], startPoint: .top, endPoint: .bottom)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// 雪の粒（決まった並び。毎こま作り直さない）
struct SnowField: View {
    var count = 70
    var seed: UInt64 = 7

    var body: some View {
        Canvas { ctx, size in
            var s = seed
            func r() -> Double {
                s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Double(s >> 33) / Double(1 << 31)
            }
            for _ in 0..<count {
                let x = r() * size.width, y = r() * size.height, d = 1.2 + r() * 2.6
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(Theme.snow.opacity(0.25 + r() * 0.5)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 押したときに少し沈むボタン（雪の上の札）
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 窓の灯のような主なボタン（黄色の地に群青の文字）
struct LampButton: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var id: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 17, weight: .bold)) }
                Text(title).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.deep)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                    .fill(Theme.lamp)
                    .shadow(color: Theme.lampDeep.opacity(0.55), radius: 12, y: 0)
            )
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}

/// 雪色のふちだけの、二番目のボタン
struct FrostButton: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var id: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 15, weight: .bold)) }
                Text(title).font(Theme.body(16, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.snow)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                    .fill(Theme.dusk)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.frost.opacity(0.5), lineWidth: 1.2))
            )
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}
