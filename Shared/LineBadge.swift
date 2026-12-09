import SwiftUI

/// Color RGB a partir de "#RRGGBB".
struct RGB {
    let r: Double, g: Double, b: Double

    init?(hex: String?) {
        guard var s = hex?.trimmingCharacters(in: .whitespaces) else { return nil }
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        r = Double((v >> 16) & 0xFF) / 255
        g = Double((v >> 8) & 0xFF) / 255
        b = Double(v & 0xFF) / 255
    }

    var color: Color { Color(red: r, green: g, blue: b) }
    var isLight: Bool { 0.299 * r + 0.587 * g + 0.114 * b > 0.6 }
}

/// Pastilla con la letra de la línea en su color.
struct LineBadge: View {
    let label: String
    let colorHex: String?
    var compact = false

    var body: some View {
        let rgb = RGB(hex: colorHex)
        Text(label)
            .font(compact ? .caption.bold() : .headline.bold())
            .foregroundStyle((rgb?.isLight ?? false) ? Color.black : Color.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(minWidth: compact ? 26 : 36, minHeight: compact ? 20 : 30)
            .padding(.horizontal, 3)
            .background(rgb?.color ?? .blue, in: RoundedRectangle(cornerRadius: compact ? 4 : 7))
    }
}
