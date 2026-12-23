import SwiftUI
import UIKit

extension Color {
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        func ui(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }

    static let paper = pair(0xF4EEDF, 0x0A0E0C)
    static let card = pair(0xFFFDF7, 0x141B17)
    static let ink = pair(0x14110B, 0xF3E9CF)
    static let faded = pair(0x5E5644, 0xB9AE93)
    static let goldText = pair(0x7F5E17, 0xD9B45F)
    static let line = pair(0xDDD2B8, 0x2A332D)
    static let gold = pair(0xD9B45F, 0xD9B45F)
    static let onGold = pair(0x14110B, 0x14110B)
    static let emerald = pair(0x1E7A5C, 0x1E7A5C)
    static let pine = pair(0x123A2C, 0x123A2C)
    static let ivory = pair(0xF3E9CF, 0xF3E9CF)
}

extension Font {
    static func title(_ size: CGFloat, _ style: TextStyle = .title2) -> Font { .custom("Alexandria-Bold", size: size, relativeTo: style) }
    static func body(_ size: CGFloat = 16, _ style: TextStyle = .body) -> Font { .custom("IBMPlexSansArabic-Regular", size: size, relativeTo: style) }
    static func medium(_ size: CGFloat = 16, _ style: TextStyle = .body) -> Font { .custom("IBMPlexSansArabic-Medium", size: size, relativeTo: style) }
    static func bold(_ size: CGFloat = 16, _ style: TextStyle = .body) -> Font { .custom("IBMPlexSansArabic-Bold", size: size, relativeTo: style) }
    static func quran(_ size: CGFloat = 26) -> Font { .custom("AmiriQuran-Regular", size: size, relativeTo: .title2) }
}

/// النجمة الثمانية: علامة الموقع نفسها.
struct EightStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), outer = min(rect.width, rect.height) / 2
        let inner = outer * cos(.pi / 4) / cos(.pi / 8)
        var path = Path()
        for i in 0..<16 {
            let angle = CGFloat(i) * .pi / 8 - .pi / 2, r = i.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle))
            i == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bold())
            .foregroundStyle(Color.onGold)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.gold, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.title(20, .title3))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct EmptyNote: View {
    let icon: String
    let title: String
    let note: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 32)).foregroundStyle(Color.goldText)
            Text(title).font(.title(18, .headline)).foregroundStyle(Color.ink)
            Text(note).font(.body()).foregroundStyle(Color.faded)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(32)
    }
}

/// شكل القوائم الموحد.
extension View {
    func plainList() -> some View {
        listStyle(.plain).scrollContentBackground(.hidden).background(Color.paper)
    }

    func plainRow() -> some View {
        listRowBackground(Color.clear).listRowSeparatorTint(Color.line).listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 12))
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { ["system": L("تلقائي", "Automatic"), "light": L("فاتح", "Light"), "dark": L("داكن", "Dark")][rawValue]! }
    var scheme: ColorScheme? { self == .light ? .light : self == .dark ? .dark : nil }
}
