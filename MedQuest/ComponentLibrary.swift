import SwiftUI

/// Large 3D-style button that presses down on tap.
struct ChunkyButton: View {
    var title: String
    var color: Color = Brand.primary
    var dark: Color = Brand.primaryDark
    var enabled: Bool = true
    var action: () -> Void
    @State private var pressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Button(action: { if enabled { action() } }) {
            Text(title).font(Brand.font(18, .heavy)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(enabled ? color : Color.gray.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .offset(y: pressed && enabled ? (reduceMotion ? 1 : 4) : 0)
                .scaleEffect(pressed && enabled && !reduceMotion ? 0.985 : 1)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(enabled ? dark : Color.gray.opacity(0.6))
                        .offset(y: 5)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .simultaneousGesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in pressed = true }
            .onEnded { _ in pressed = false })
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: pressed)
        .accessibilityLabel(title)
    }
}

struct StatPill: View {
    var icon: String; var value: String; var color: Color
    var pulse: Bool = false
    @State private var pulsing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(color)
                .scaleEffect(pulsing && pulse && !reduceMotion ? 1.22 : 1)
                .animation(pulse && !reduceMotion
                           ? .easeInOut(duration: 0.55).repeatForever(autoreverses: true) : nil,
                           value: pulsing)
                .onAppear { pulsing = true }
            Text(value).font(Brand.font(15, .heavy)).monospacedDigit()
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(Color.primary.opacity(0.06)).clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

struct OptionCard: View {
    var text: String
    var state: State = .idle
    var action: () -> Void
    enum State: Equatable { case idle, selected, correct, wrong }
    @State private var pop: CGFloat = 1
    @State private var shakeAmount: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Button(action: action) {
            HStack {
                Text(text).font(Brand.font(16, .semibold))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if state == .correct { Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.correct) }
                if state == .wrong { Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.wrong) }
            }
            .padding(14).frame(minHeight: 54)
            .background(bg).clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(border, lineWidth: state == .correct ? 3.5 : 2.5))
            .overlay {
                if state == .correct && !reduceMotion {
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Brand.correct.opacity(0.55), lineWidth: 3)
                        .scaleEffect(pop)
                        .opacity(Double(max(0, 2 - pop)))
                }
            }
            .scaleEffect(state == .correct && !reduceMotion ? min(pop, 1.035) : 1)
            .modifier(ShakeEffect(amount: shakeAmount))
        }.buttonStyle(.plain)
        .onChange(of: state) { _, newState in
            guard !reduceMotion else { return }
            if newState == .correct {
                pop = 1
                withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { pop = 1.10 }
                withAnimation(.easeOut(duration: 0.45).delay(0.05)) { pop = 1.28 }
            } else if newState == .wrong {
                shakeAmount = 0
                withAnimation(.linear(duration: 0.34)) { shakeAmount = 1 }
            }
        }
    }
    private var bg: Color {
        switch state {
        case .selected: return Brand.primary.opacity(0.12)
        case .correct: return Brand.correct.opacity(0.15)
        case .wrong: return Brand.wrong.opacity(0.15)
        case .idle: return Color.primary.opacity(0.04)
        }
    }
    private var border: Color {
        switch state {
        case .selected: return Brand.primary
        case .correct: return Brand.correct
        case .wrong: return Brand.wrong
        case .idle: return Color.primary.opacity(0.18)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.primary.opacity(0.10), lineWidth: 1.5))
    }
}

struct ProgressBar: View {
    var value: Double; var color: Color = Brand.correct
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule().fill(color)
                    .frame(width: max(10, geo.size.width * min(1, max(0, value))))
                    .overlay(alignment: .top) {
                        Capsule().fill(Color.white.opacity(0.35))
                            .frame(height: 5).padding(.horizontal, 4).padding(.top, 2)
                    }
                    .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.85),
                               value: value)
            }
        }.frame(height: 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(min(1, max(0, value)) * 100))%")
    }
}

/// Horizontal decaying shake (wrong-answer pattern); amount 0→1.
struct ShakeEffect: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = sin(amount * .pi * 4) * 9 * (1 - amount)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

/// Reward number that counts up once (XP/gems), final value instantly
/// when Reduce Motion is on.
struct CountUpText: View {
    var target: Int
    var prefix: String = ""
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Text("\(prefix)\(shown)").monospacedDigit()
            .task {
                guard target > 0 else { shown = target; return }
                if reduceMotion { shown = target; return }
                shown = 0
                let steps = min(target, 24)
                for i in 1...steps {
                    try? await Task.sleep(nanoseconds: 34_000_000)
                    shown = target * i / steps
                }
                shown = target
            }
    }
}

/// Expanding fading ring behind a mascot/node on success.
struct AuraRing: View {
    var color: Color
    var size: CGFloat
    var active: Bool
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Circle().stroke(color.opacity(active && !reduceMotion ? 0.55 : 0), lineWidth: 4)
            .frame(width: size, height: size)
            .scaleEffect(expanded && active && !reduceMotion ? 1.45 : 1)
            .opacity(expanded && active && !reduceMotion ? 0 : 1)
            .onChange(of: active) { _, on in
                guard on, !reduceMotion else { expanded = false; return }
                expanded = false
                withAnimation(.easeOut(duration: 0.55)) { expanded = true }
            }
            .allowsHitTesting(false)
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text).font(Brand.font(20, .heavy)).frame(maxWidth: .infinity, alignment: .leading)
    }
}
