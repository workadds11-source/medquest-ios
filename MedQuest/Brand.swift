import SwiftUI

/// Single identity source. Palette inspired by the user-supplied UMST Rwanda
/// image (black + strong red + white); all artwork in the app is original.
enum Brand {
    static let appName = "MedQuest"
    static let displayName = "MedQuest"
    static let subtitle = "UMST University · Rwanda"
    static let primary = Color(red: 0.85, green: 0.05, blue: 0.10)      // strong red
    static let primaryDark = Color(red: 0.58, green: 0.02, blue: 0.06)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)          // near black
    static let correct = Color(red: 0.10, green: 0.62, blue: 0.28)
    static let correctDark = Color(red: 0.05, green: 0.42, blue: 0.18)
    static let wrong = Color(red: 0.98, green: 0.38, blue: 0.32)        // coral, distinct from brand red
    static let wrongDark = Color(red: 0.72, green: 0.20, blue: 0.16)
    static let gold = Color(red: 0.98, green: 0.72, blue: 0.10)
    static let goldDark = Color(red: 0.78, green: 0.52, blue: 0.04)
    static let gem = Color(red: 0.10, green: 0.55, blue: 0.85)
    static let heart = Color(red: 0.92, green: 0.20, blue: 0.35)
    static let streak = Color(red: 0.98, green: 0.45, blue: 0.05)
    static func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

enum MascotMood { case happy, sad, encouraging }

/// Original friendly cell mascot drawn with SwiftUI shapes.
struct CellMascot: View {
    var mood: MascotMood = .happy
    var size: CGFloat = 110
    var body: some View {
        ZStack {
            // cilia
            ForEach(0..<10, id: \.self) { i in
                Capsule().fill(Brand.primary.opacity(0.55))
                    .frame(width: size*0.045, height: size*0.16)
                    .offset(y: -size*0.50)
                    .rotationEffect(.degrees(Double(i) * 36))
            }
            Circle().fill(LinearGradient(colors: [Color(red:1,green:0.55,blue:0.5), Brand.primary],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size, height: size)
                .overlay(Circle().stroke(Brand.primaryDark, lineWidth: size*0.03))
            Circle().fill(Color.white.opacity(0.35)).frame(width: size*0.62, height: size*0.62)
                .offset(x: -size*0.08, y: -size*0.08)
            // nucleus
            Circle().fill(Brand.ink.opacity(0.85)).frame(width: size*0.34, height: size*0.34)
                .offset(x: size*0.16, y: size*0.18)
            // eyes
            HStack(spacing: size*0.22) {
                eye; eye
            }.offset(y: -size*0.10)
            // cheeks
            HStack(spacing: size*0.52) {
                Circle().fill(Color.white.opacity(0.55)).frame(width: size*0.14, height: size*0.14)
                Circle().fill(Color.white.opacity(0.55)).frame(width: size*0.14, height: size*0.14)
            }.offset(y: size*0.06)
            mouth.offset(y: size*0.10)
            if mood == .encouraging {
                Image(systemName: "hand.thumbsup.fill").foregroundStyle(Brand.gold)
                    .font(.system(size: size*0.24)).offset(x: size*0.52, y: -size*0.30)
            }
        }.frame(width: size*1.25, height: size*1.25)
    }
    private var eye: some View {
        Group {
            if mood == .sad {
                Capsule().fill(Color.white).frame(width: size*0.11, height: size*0.035)
            } else {
                ZStack {
                    Circle().fill(Color.white).frame(width: size*0.16, height: size*0.16)
                    Circle().fill(Brand.ink).frame(width: size*0.085, height: size*0.085)
                }
            }
        }
    }
    @ViewBuilder private var mouth: some View {
        switch mood {
        case .happy, .encouraging:
            Path { p in
                p.move(to: CGPoint(x: 0, y: 0))
                p.addQuadCurve(to: CGPoint(x: size*0.30, y: 0),
                               control: CGPoint(x: size*0.15, y: size*0.22))
            }.stroke(Color.white, style: StrokeStyle(lineWidth: size*0.045, lineCap: .round))
            .frame(width: size*0.30, height: size*0.16)
        case .sad:
            Path { p in
                p.move(to: CGPoint(x: 0, y: size*0.14))
                p.addQuadCurve(to: CGPoint(x: size*0.30, y: size*0.14),
                               control: CGPoint(x: size*0.15, y: -size*0.06))
            }.stroke(Color.white, style: StrokeStyle(lineWidth: size*0.045, lineCap: .round))
            .frame(width: size*0.30, height: size*0.16)
        }
    }
}

/// Original shield mark (academic motif, not the university logo).
struct ShieldMark: View {
    var size: CGFloat = 54
    var body: some View {
        ZStack {
            ShieldShape().fill(Brand.ink).frame(width: size, height: size*1.12)
            ShieldShape().stroke(Color.white, lineWidth: size*0.045)
                .frame(width: size*0.84, height: size*0.95)
            VStack(spacing: size*0.04) {
                HStack(spacing: size*0.05) {
                    ForEach(0..<3, id: \.self) { _ in
                        Image(systemName: "star.fill").font(.system(size: size*0.11)).foregroundStyle(Brand.gold)
                    }
                }
                Image(systemName: "cross.case.fill").font(.system(size: size*0.34)).foregroundStyle(Brand.primary)
            }.offset(y: -size*0.04)
        }
    }
}
struct ShieldShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.height*0.55))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY),
                       control: CGPoint(x: r.maxX, y: r.height*0.88))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.height*0.55),
                       control: CGPoint(x: r.minX, y: r.height*0.88))
        p.closeSubpath()
        return p
    }
}
