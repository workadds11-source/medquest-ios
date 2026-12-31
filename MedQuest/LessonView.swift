import SwiftUI

struct LessonSession: Identifiable {
    let id = UUID()
    let title: String
    let questions: [Question]
    let lessonID: String?
    let isTest: Bool
    let isReview: Bool
}

struct LessonView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: LessonSession
    @State private var queue: [Question] = []
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var checked = false
    @State private var wasCorrect = false
    @State private var mistakes = 0
    @State private var answered = 0
    @State private var correctCount = 0
    @State private var startDate = Date()
    @State private var showExit = false
    @State private var finished = false
    @State private var earnedXP = 0
    @State private var practiceMode = false
    @State private var showHearts = false
    // matching state
    @State private var matchedTerms: Set<String> = []
    @State private var pickedTerm: String? = nil
    @State private var matchingErrors = 0
    @State private var shuffledDefs: [String] = []
    // Open-UI micro-interaction state
    @State private var combo = 0
    @State private var bestCombo = 0
    @State private var comboPop: CGFloat = 1
    @State private var mascotBounce: CGFloat = 0
    @State private var correctTick = 0
    @State private var wrongTick = 0
    @State private var celebrate = false

    private var question: Question? { index < queue.count ? queue[index] : nil }
    private var progress: Double {
        queue.isEmpty ? 0 : Double(index) / Double(max(queue.count, session.questions.count))
    }
    private var canCheck: Bool {
        guard let q = question else { return false }
        if q.kind == .matching { return matchedTerms.count == q.pairs.count }
        return selected != nil
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if finished { summary } else { lessonBody }
        }
        .onAppear {
            if queue.isEmpty { queue = session.questions; startDate = Date(); prepareMatching() }
            store.refillHearts()
        }
        .confirmationDialog("Leave this lesson?", isPresented: $showExit, titleVisibility: .visible) {
            Button("Leave and lose progress", role: .destructive) { dismiss() }
            Button("Keep learning", role: .cancel) {}
        } message: { Text("Your progress in this lesson will not be saved.") }
        .sheet(isPresented: $showHearts) { heartsSheet }
    }

    private var lessonBody: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Button { showExit = true } label: {
                    Image(systemName: "xmark").font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.secondary).frame(width: 44, height: 44)
                }.accessibilityLabel("Exit")
                ProgressBar(value: progress)
                StatPill(icon: "heart.fill", value: "\(store.s.hearts)", color: Brand.heart)
            }
            if combo >= 2 {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(Brand.streak)
                    Text(comboText).font(Brand.font(combo >= 8 ? 19 : combo >= 5 ? 17 : 15, .heavy))
                        .foregroundStyle(Brand.streak)
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Brand.gold.opacity(0.18)).clipShape(Capsule())
                .overlay(Capsule().stroke(Brand.gold.opacity(0.6), lineWidth: 1.5))
                .scaleEffect(reduceMotion ? 1 : comboPop)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("Correct answers in a row: \(combo)")
            }
            if let q = question {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 12) {
                            ZStack {
                                AuraRing(color: Brand.correct, size: 72, active: checked && wasCorrect)
                                CellMascot(mood: checked ? (wasCorrect ? .happy : .sad) : .encouraging, size: 64)
                                    .offset(y: reduceMotion ? 0 : mascotBounce)
                                    .scaleEffect(checked && wasCorrect && !reduceMotion ? 1.08 : 1)
                            }
                            Text(q.prompt).font(Brand.font(20, .heavy))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if q.kind == .matching { matchingView(q) }
                        else {
                            ForEach(q.options.indices, id: \.self) { i in
                                OptionCard(text: q.options[i], state: optionState(q, i)) {
                                    if !checked { selected = i }
                                }
                            }
                        }
                    }.padding(.bottom, 20)
                }
                if !checked {
                    ChunkyButton(title: "Check", color: Brand.correct, dark: Brand.correctDark,
                                 enabled: canCheck) { check(q) }
                }
            }
        }
        .padding(20)
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7), value: combo)
        .sensoryFeedback(.success, trigger: correctTick)
        .sensoryFeedback(.error, trigger: wrongTick)
        .overlay(alignment: .bottom) {
            if checked, let q = question { feedbackSheet(q) }
        }
    }

    private var comboText: String {
        switch combo {
        case 8...: return "Legendary combo x\(combo)!"
        case 5...: return "Combo on fire x\(combo)!"
        case 3...: return "Combo x\(combo) - keep going!"
        default: return "Combo x\(combo)"
        }
    }

    private func optionState(_ q: Question, _ i: Int) -> OptionCard.State {
        if checked {
            if i == q.correctIndex { return .correct }
            if i == selected { return .wrong }
            return .idle
        }
        return selected == i ? .selected : .idle
    }

    private func matchingView(_ q: Question) -> some View {
        VStack(spacing: 12) {
            ForEach(q.pairs, id: \.0) { pair in
                Button {
                    if !matchedTerms.contains(pair.0) { pickedTerm = pair.0 }
                } label: {
                    HStack {
                        Text(pair.0).font(Brand.font(15, .heavy)).environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        if matchedTerms.contains(pair.0) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.correct)
                        }
                    }
                    .padding(12).frame(minHeight: 48)
                    .background(pickedTerm == pair.0 ? Brand.primary.opacity(0.15) : Color.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(pickedTerm == pair.0 ? Brand.primary : Color.primary.opacity(0.15), lineWidth: 2))
                }.buttonStyle(.plain).disabled(checked)
            }
            Divider()
            ForEach(shuffledDefs, id: \.self) { def in
                let done = q.pairs.contains { matchedTerms.contains($0.0) && $0.1 == def }
                Button { tapDefinition(def, q: q) } label: {
                    Text(def).font(Brand.font(15, .semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).frame(minHeight: 48)
                        .background(done ? Brand.correct.opacity(0.15) : Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .opacity(done ? 0.55 : 1)
                }.buttonStyle(.plain).disabled(checked || done)
            }
            if matchingErrors > 0 {
                Text("Wrong attempts: \(matchingErrors)").font(Brand.font(13, .semibold)).foregroundStyle(Brand.wrong)
            }
        }
    }

    private func tapDefinition(_ def: String, q: Question) {
        guard let term = pickedTerm else { return }
        if q.pairs.first(where: { $0.0 == term })?.1 == def {
            matchedTerms.insert(term); pickedTerm = nil
        } else {
            matchingErrors += 1
            SoundPlayer.shared.play(correct: false, enabled: store.s.soundOn)
        }
    }

    private func prepareMatching() {
        guard let q = question, q.kind == .matching else { return }
        shuffledDefs = seededShuffle(q.pairs.map(\.1), seed: q.id + "defs")
        matchedTerms = []; pickedTerm = nil; matchingErrors = 0
    }

    private func check(_ q: Question) {
        answered += 1
        if q.kind == .matching {
            wasCorrect = matchingErrors == 0
        } else {
            wasCorrect = selected == q.correctIndex
        }
        checked = true
        store.recordAnswer(questionID: q.id, correct: wasCorrect)
        SoundPlayer.shared.play(correct: wasCorrect, enabled: store.s.soundOn)
        if wasCorrect {
            correctCount += 1
            combo += 1
            bestCombo = max(bestCombo, combo)
            correctTick += 1
            if !reduceMotion {
                comboPop = 1.35
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { comboPop = 1 }
                mascotBounce = -12
                withAnimation(.spring(response: 0.38, dampingFraction: 0.45)) { mascotBounce = 0 }
            }
        } else {
            mistakes += 1
            combo = 0
            wrongTick += 1
            if !reduceMotion {
                mascotBounce = 6
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { mascotBounce = 0 }
            }
            queue.append(q)   // wrong questions repeat at the end until correct
            if !practiceMode { store.loseHeart() }
        }
    }

    private func feedbackSheet(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: wasCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 30)).foregroundStyle(wasCorrect ? Brand.correct : Brand.wrong)
                Text(wasCorrect ? (combo >= 5 ? "Amazing! Combo x\(combo)" : combo >= 3 ? "Great! Combo x\(combo)" : "Correct! Well done") : "Not quite")
                    .font(Brand.font(20, .heavy))
                    .foregroundStyle(wasCorrect ? Brand.correctDark : Brand.wrongDark)
            }
            if !wasCorrect && q.kind != .matching {
                Text("Correct answer: \(q.options[q.correctIndex])").font(Brand.font(16, .bold))
            }
            Text(q.explanation).font(Brand.font(15, .semibold))
            Text("Source: \(q.source)").font(Brand.font(12, .semibold)).foregroundStyle(.secondary)
            ChunkyButton(title: "Continue",
                         color: wasCorrect ? Brand.correct : Brand.wrong,
                         dark: wasCorrect ? Brand.correctDark : Brand.wrongDark) { advance() }
        }
        .padding(20)
        .background((wasCorrect ? Brand.correct : Brand.wrong).opacity(0.14))
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.15), radius: 16, y: -4)
        .transition(.move(edge: .bottom))
        .animation(.spring(response: 0.35), value: checked)
    }

    private func advance() {
        checked = false; selected = nil
        if store.s.hearts == 0 && !practiceMode && index + 1 < queue.count {
            showHearts = true
            return
        }
        index += 1
        if index >= queue.count { finish() } else { prepareMatching() }
    }

    private func finish() {
        let seconds = Int(Date().timeIntervalSince(startDate))
        if let id = session.lessonID {
            earnedXP = store.completeLesson(id: id, perfect: mistakes == 0,
                                            seconds: seconds, isTest: session.isTest)
        } else {
            earnedXP = 5
            store.addXP(5)
            store.touchStreak()
            if store.s.hearts < 5 { store.s.hearts += 1 }   // practice refills a heart
        }
        finished = true
        SoundPlayer.shared.playFanfare(enabled: store.s.soundOn)
        if !reduceMotion {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.65)) { celebrate = true }
            }
        } else { celebrate = true }
    }

    private var heartsSheet: some View {
        VStack(spacing: 18) {
            CellMascot(mood: .sad, size: 90)
            Text("You are out of hearts!").font(Brand.font(24, .heavy))
            Text("Hearts refill one every 30 minutes. Refill with gems, or finish this lesson as practice.")
                .font(Brand.font(15, .semibold)).multilineTextAlignment(.center)
            ChunkyButton(title: "Refill hearts - 50 gems (you have \(store.s.gems))",
                         color: Brand.gem, dark: Brand.gem.opacity(0.7),
                         enabled: store.s.gems >= 50) {
                if store.buyHeartsWithGems() { showHearts = false; index += 1; prepareMatching() }
            }
            ChunkyButton(title: "Continue as practice", color: Brand.ink, dark: .black) {
                practiceMode = true; showHearts = false; index += 1; prepareMatching()
            }
            Button("Leave lesson") { showHearts = false; dismiss() }
                .font(Brand.font(16, .bold)).foregroundStyle(Brand.wrong).frame(minHeight: 44)
        }.padding(24).presentationDetents([.medium])
    }

    private var summary: some View {
        let seconds = Int(Date().timeIntervalSince(startDate))
        let acc = answered == 0 ? 0 : Int(Double(correctCount) / Double(answered) * 100)
        return VStack(spacing: 20) {
            Spacer()
            ZStack {
                if mistakes == 0 {
                    ForEach(0..<10, id: \.self) { i in
                        Image(systemName: i % 2 == 0 ? "star.fill" : "sparkles")
                            .foregroundStyle(Brand.gold)
                            .font(.system(size: i % 3 == 0 ? 24 : 16))
                            .offset(x: celebrate && !reduceMotion ? CGFloat(cos(Double(i) * 0.628) * 105) : 0,
                                    y: celebrate && !reduceMotion ? CGFloat(sin(Double(i) * 0.628) * 85) : 0)
                            .opacity(celebrate ? 1 : 0)
                            .scaleEffect(celebrate ? 1 : 0.3)
                    }
                    AuraRing(color: Brand.gold, size: 150, active: celebrate)
                }
                CellMascot(mood: .happy, size: 130)
                    .scaleEffect(celebrate && !reduceMotion ? 1.06 : 1)
                    .offset(y: celebrate && !reduceMotion ? -6 : 0)
            }
            Text(mistakes == 0 ? "Perfect lesson!" : "Lesson complete!").font(Brand.font(30, .heavy))
            if bestCombo >= 3 {
                Label("Best combo: x\(bestCombo)", systemImage: "flame.fill")
                    .font(Brand.font(15, .heavy)).foregroundStyle(Brand.streak)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Brand.gold.opacity(0.18)).clipShape(Capsule())
            }
            HStack(spacing: 12) {
                summaryXPStat
                summaryStat(icon: "target", color: Brand.correct, value: "\(acc)%", label: "Accuracy")
                summaryStat(icon: "clock.fill", color: Brand.gem,
                            value: "\(seconds / 60):\(String(format: "%02d", seconds % 60))", label: "Time")
                summaryStat(icon: "flame.fill", color: Brand.streak, value: "\(store.s.streak)", label: "Day streak")
            }
            if practiceMode {
                Text("Finished as practice after running out of hearts.").font(Brand.font(14, .semibold)).foregroundStyle(.secondary)
            }
            Spacer()
            ChunkyButton(title: "Continue") { dismiss() }
        }.padding(24)
    }
    private var summaryXPStat: some View {
        VStack(spacing: 4) {
            Image(systemName: "bolt.fill").foregroundStyle(Brand.gold).font(.system(size: 22))
            CountUpText(target: earnedXP, prefix: "+").font(Brand.font(18, .heavy))
            Text("XP").font(Brand.font(12, .bold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(Brand.gold.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("XP earned: \(earnedXP)")
    }
    private func summaryStat(icon: String, color: Color, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(color).font(.system(size: 22))
                .scaleEffect(icon == "flame.fill" && celebrate && !reduceMotion ? 1.25 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.5), value: celebrate)
            Text(value).font(Brand.font(18, .heavy)).monospacedDigit()
            Text(label).font(Brand.font(12, .bold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(color.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
