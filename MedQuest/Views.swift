import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Group {
            if store.s.onboarded { MainTabs() } else { OnboardingView() }
        }
        .environment(\.layoutDirection, .leftToRight)
        .preferredColorScheme(store.s.theme == "dark" ? .dark : store.s.theme == "light" ? .light : nil)
    }
}

struct TopBar: View {
    @EnvironmentObject var store: Store
    var body: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(store.subjects) { subj in
                    Button {
                        store.s.currentSubjectID = subj.id
                    } label: {
                        Label(subj.english,
                              systemImage: store.s.currentSubjectID == subj.id ? "checkmark" : subj.icon)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.currentSubject.icon).foregroundStyle(Brand.primary)
                    Text(store.currentSubject.english).font(Brand.font(15, .heavy))
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(Brand.primary.opacity(0.10)).clipShape(Capsule())
            }.accessibilityLabel("Switch subject")
            Spacer()
            StatPill(icon: "flame.fill", value: "\(store.s.streak)", color: Brand.streak, pulse: store.s.streak > 0)
            StatPill(icon: "bolt.fill", value: "\(store.s.xp)", color: Brand.gold)
            StatPill(icon: "diamond.fill", value: "\(store.s.gems)", color: Brand.gem)
            StatPill(icon: "heart.fill", value: "\(store.s.hearts)", color: Brand.heart)
        }
    }
}

struct MainTabs: View {
    var body: some View {
        TabView {
            HomeView().tabItem { Label("Home", systemImage: "house.fill") }
            ReviewView().tabItem { Label("Review", systemImage: "arrow.triangle.2.circlepath") }
            LeaderboardView().tabItem { Label("League", systemImage: "trophy.fill") }
            AchievementsView().tabItem { Label("Achievements", systemImage: "medal.fill") }
            ProfileView().tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
        }
        .tint(Brand.primary)
    }
}

// MARK: - Home / winding path
struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var session: LessonSession? = nil
    @State private var chestMessage: String? = nil
    @State private var pressedNode: String? = nil
    @State private var openingChest: String? = nil
    @State private var nodePulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let offsets: [CGFloat] = [0, -55, -85, -55, 0, 55, 85, 55]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    TopBar()
                    header
                    dailyGoalCard
                    ForEach(0..<store.currentSubject.units, id: \.self) { unit in
                        unitSection(unit)
                    }
                    Text("All progress is saved on your device only - no account, no server.")
                        .font(Brand.font(12, .semibold)).foregroundStyle(.secondary)
                        .padding(.bottom, 24)
                }.padding(.horizontal, 20).padding(.top, 8)
            }
            .navigationBarHidden(true)
            .onAppear { nodePulse = true }
            .fullScreenCover(item: $session) { LessonView(session: $0) }
            .alert("Reward chest", isPresented: Binding(
                get: { chestMessage != nil }, set: { if !$0 { chestMessage = nil } })) {
                Button("Awesome!") { chestMessage = nil }
            } message: { Text(chestMessage ?? "") }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ShieldMark(size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(Brand.appName).font(Brand.font(22, .heavy))
                Text(Brand.subtitle).font(Brand.font(13, .bold)).foregroundStyle(Brand.primary)
                    .environment(\.layoutDirection, .leftToRight)
            }
            Spacer()
            CellMascot(mood: .encouraging, size: 58)
        }
    }

    private var dailyGoalCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Daily goal: \(store.s.dailyGoalMinutes) minutes", systemImage: "target")
                        .font(Brand.font(16, .heavy))
                    Spacer()
                    Text("\(store.todayMinutes)/\(store.s.dailyGoalMinutes) min")
                        .font(Brand.font(14, .bold)).foregroundStyle(.secondary).monospacedDigit()
                }
                ProgressBar(value: Double(store.todayMinutes) / Double(max(1, store.s.dailyGoalMinutes)),
                            color: Brand.gold)
                Text(store.todayMinutes >= store.s.dailyGoalMinutes
                     ? "Daily goal reached!" : "Today: \(store.todayXP) XP - one lesson brings you closer.")
                    .font(Brand.font(13, .semibold)).foregroundStyle(.secondary)
            }
        }
    }

    private func unitSection(_ unit: Int) -> some View {
        let subj = store.currentSubject
        return VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unit \(unit + 1)").font(Brand.font(13, .bold)).foregroundStyle(.white.opacity(0.85))
                    Text(subj.english).font(Brand.font(18, .heavy)).foregroundStyle(.white)
                }
                Spacer()
                Image(systemName: subj.icon).font(.system(size: 26)).foregroundStyle(.white)
            }
            .padding(16)
            .background(LinearGradient(colors: [Brand.primary, Brand.primaryDark],
                                       startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 20))

            ForEach(0..<4, id: \.self) { lesson in
                node(subj: subj, unit: unit, lesson: lesson)
                if lesson == 2 { chestNode(subj: subj, unit: unit) }
            }
        }
    }

    private func node(subj: Subject, unit: Int, lesson: Int) -> some View {
        let id = subj.lessonID(unit: unit, lesson: lesson)
        let done = store.isCompleted(id)
        let unlocked = store.isUnlocked(subject: subj, unit: unit, lesson: lesson)
        let isTest = lesson == 3
        let x = offsets[(unit * 4 + lesson) % offsets.count]
        return VStack(spacing: 4) {
            Button {
                guard unlocked else { return }
                session = LessonSession(
                    title: subj.lessonTitle(unit: unit, lesson: lesson),
                    questions: QuestionFactory.questions(subject: subj, unit: unit, lesson: lesson),
                    lessonID: id, isTest: isTest, isReview: false)
            } label: {
                ZStack {
                    if unlocked && !done && !reduceMotion {
                        Circle().stroke(Brand.primary.opacity(0.45), lineWidth: 4)
                            .frame(width: 74, height: 74)
                            .scaleEffect(nodePulse ? 1.28 : 1)
                            .opacity(nodePulse ? 0 : 0.8)
                            .animation(.easeOut(duration: 1.15).repeatForever(autoreverses: false),
                                       value: nodePulse)
                    }
                    Circle().fill(done ? Brand.goldDark : unlocked ? Brand.primaryDark : Color.gray.opacity(0.5))
                        .frame(width: 74, height: 74).offset(y: 5)
                    Circle().fill(done ? Brand.gold : unlocked ? Brand.primary : Color.gray.opacity(0.35))
                        .frame(width: 74, height: 74)
                        .offset(y: pressedNode == id && !reduceMotion ? 4 : 0)
                    Image(systemName: done ? "checkmark" : !unlocked ? "lock.fill" : isTest ? "trophy.fill" : "star.fill")
                        .font(.system(size: 28, weight: .heavy)).foregroundStyle(.white)
                        .offset(y: pressedNode == id && !reduceMotion ? 4 : 0)
                }
                .scaleEffect(pressedNode == id && !reduceMotion ? 0.94 : 1)
            }
            .buttonStyle(.plain).disabled(!unlocked)
            .simultaneousGesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if unlocked { pressedNode = id } }
                .onEnded { _ in pressedNode = nil })
            .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: pressedNode)
            .accessibilityLabel(subj.lessonTitle(unit: unit, lesson: lesson))
            Text(subj.lessonTitle(unit: unit, lesson: lesson))
                .font(Brand.font(13, .bold))
                .foregroundStyle(unlocked ? .primary : .secondary)
        }
        .frame(maxWidth: .infinity)
        .offset(x: x)
    }

    private func chestNode(subj: Subject, unit: Int) -> some View {
        let available = store.chestAvailable(subject: subj, unit: unit)
        let claimed = store.s.claimedChests.contains("\(subj.id)-u\(unit)-chest")
        return VStack(spacing: 4) {
            Button {
                if let gems = store.claimChest(subject: subj, unit: unit) {
                    SoundPlayer.shared.playFanfare(enabled: store.s.soundOn)
                    let chestID = "\(subj.id)-u\(unit)-chest"
                    if reduceMotion {
                        chestMessage = "You opened the chest and got \(gems) gems!"
                    } else {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.45)) {
                            openingChest = chestID
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                            chestMessage = "You opened the chest and got \(gems) gems!"
                            openingChest = nil
                        }
                    }
                } else if !claimed {
                    chestMessage = "Complete the three unit lessons first to open the chest."
                }
            } label: {
                let opening = openingChest == "\(subj.id)-u\(unit)-chest"
                ZStack {
                    if opening && !reduceMotion {
                        ForEach(0..<6, id: \.self) { i in
                            Image(systemName: "sparkles").foregroundStyle(Brand.gold)
                                .font(.system(size: 15))
                                .offset(x: CGFloat(cos(Double(i) * 1.047) * 52),
                                        y: CGFloat(sin(Double(i) * 1.047) * 40))
                        }
                    }
                    RoundedRectangle(cornerRadius: 18)
                        .fill(available || opening ? Brand.gold : Color.gray.opacity(0.30))
                        .frame(width: 74, height: 62)
                    Image(systemName: claimed || opening ? "shippingbox.fill" : "gift.fill")
                        .font(.system(size: 28)).foregroundStyle(.white)
                        .rotationEffect(.degrees(opening && !reduceMotion ? -10 : 0))
                }
                .scaleEffect(opening && !reduceMotion ? 1.18 : 1)
                .offset(y: opening && !reduceMotion ? -8 : 0)
            }.buttonStyle(.plain)
            Text(claimed ? "Chest opened" : "Reward chest").font(Brand.font(13, .bold))
                .foregroundStyle(available ? Brand.goldDark : .secondary)
        }
        .frame(maxWidth: .infinity).offset(x: 55)
    }
}

// MARK: - Review
struct ReviewView: View {
    @EnvironmentObject var store: Store
    @State private var session: LessonSession? = nil

    private func question(forID id: String) -> Question? {
        // id format: subject-u{unit}-l{lesson}-q{index}
        let parts = id.split(separator: "-").map(String.init)
        guard parts.count == 4,
              let subj = subjectCatalog.first(where: { $0.id == parts[0] }),
              let unit = Int(parts[1].dropFirst()), let lesson = Int(parts[2].dropFirst()),
              let q = Int(parts[3].dropFirst()) else { return nil }
        let questions = QuestionFactory.questions(subject: subj, unit: unit, lesson: lesson)
        return q < questions.count ? questions[q] : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    TopBar()
                    SectionTitle(text: "Review and spaced repetition")
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Questions due for review: \(store.dueQuestionIDs().count)",
                                  systemImage: "clock.arrow.circlepath").font(Brand.font(17, .heavy))
                            Text("Mistakes return after 10 minutes; correct answers are reviewed after 3 days. Finishing a review restores a heart.")
                                .font(Brand.font(14, .semibold)).foregroundStyle(.secondary)
                        }
                    }
                    ChunkyButton(title: store.dueQuestionIDs().isEmpty ? "Free practice: current subject" : "Start review",
                                 color: Brand.correct, dark: Brand.correctDark) { start() }
                    if !store.s.mistakes.isEmpty {
                        SectionTitle(text: "Your most-missed topics")
                        ForEach(store.s.mistakes.sorted(by: { $0.value > $1.value }).prefix(8), id: \.key) { item in
                            if let q = question(forID: item.key) {
                                Card {
                                    HStack {
                                        Text(q.term).font(Brand.font(15, .heavy))
                                            .environment(\.layoutDirection, .leftToRight)
                                        Spacer()
                                        Text("×\(item.value)").font(Brand.font(14, .bold)).foregroundStyle(Brand.wrong)
                                    }
                                }
                            }
                        }
                    }
                }.padding(20)
            }
            .navigationBarHidden(true)
            .onAppear { nodePulse = true }
            .fullScreenCover(item: $session) { LessonView(session: $0) }
        }
    }
    private func start() {
        let due = store.dueQuestionIDs().compactMap { question(forID: $0) }
        let questions = due.isEmpty
            ? QuestionFactory.questions(subject: store.currentSubject, unit: 0, lesson: 2)
            : Array(due.prefix(8))
        session = LessonSession(title: "Review", questions: questions,
                                lessonID: nil, isTest: false, isReview: true)
    }
}

// MARK: - Leaderboard (local league, no invented people)
struct LeaderboardView: View {
    @EnvironmentObject var store: Store
    private let tiers: [(String, Int, String)] = [
        ("Bronze", 0, "medal.fill"), ("Silver", 50, "medal.fill"),
        ("Gold", 150, "medal.fill"), ("Sapphire", 300, "diamond.fill"),
        ("Emerald", 500, "diamond.fill"), ("Legendary", 800, "crown.fill"),
    ]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    TopBar()
                    SectionTitle(text: "Weekly league")
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            let current = tiers.last(where: { store.weekXP >= $0.1 }) ?? tiers[0]
                            let next = tiers.first(where: { store.weekXP < $0.1 })
                            HStack(spacing: 12) {
                                Image(systemName: current.2).font(.system(size: 34)).foregroundStyle(Brand.gold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(current.0) League").font(Brand.font(20, .heavy))
                                    Text("This week: \(store.weekXP) XP").font(Brand.font(14, .bold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            if let next {
                                ProgressBar(value: Double(store.weekXP) / Double(next.1), color: Brand.gold)
                                Text("\(next.1 - store.weekXP) XP to reach the \(next.0) League.")
                                    .font(Brand.font(13, .semibold)).foregroundStyle(.secondary)
                            } else {
                                Text("You are in the top league this week!").font(Brand.font(14, .bold))
                            }
                        }
                    }
                    SectionTitle(text: "Your records")
                    Card {
                        VStack(spacing: 10) {
                            recordRow("flame.fill", Brand.streak, "Current streak", "\(store.s.streak) days")
                            recordRow("bolt.fill", Brand.gold, "Total XP", "\(store.s.xp)")
                            recordRow("book.fill", Brand.primary, "Lessons completed", "\(store.s.lessonsDone)")
                            recordRow("target", Brand.correct, "Answer accuracy", "\(store.accuracy)%")
                            recordRow("star.fill", Brand.gem, "Perfect lessons", "\(store.s.perfectLessons)")
                        }
                    }
                    Text("This league is local to your device: no accounts and no fake rivals. Your real standing is measured by your weekly XP and records.")
                        .font(Brand.font(12, .semibold)).foregroundStyle(.secondary)
                }.padding(20)
            }.navigationBarHidden(true)
        }
    }
    private func recordRow(_ icon: String, _ color: Color, _ label: String, _ value: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(color).frame(width: 28)
            Text(label).font(Brand.font(15, .bold))
            Spacer()
            Text(value).font(Brand.font(15, .heavy)).monospacedDigit()
        }
    }
}

// MARK: - Achievements
struct AchievementsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    TopBar()
                    SectionTitle(text: "Achievements")
                    ForEach(achievements) { ach in
                        let (done, goal) = ach.progress(store.s)
                        let claimed = store.s.claimedAchievements.contains(ach.id)
                        Card {
                            HStack(spacing: 14) {
                                Image(systemName: ach.icon).font(.system(size: 30))
                                    .foregroundStyle(done >= goal ? Brand.gold : .secondary)
                                    .frame(width: 44)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ach.title).font(Brand.font(16, .heavy))
                                    Text(ach.detail).font(Brand.font(13, .semibold)).foregroundStyle(.secondary)
                                    ProgressBar(value: Double(done) / Double(goal), color: Brand.gold)
                                    Text("\(done)/\(goal)").font(Brand.font(12, .bold)).foregroundStyle(.secondary)
                                }
                                if claimed {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.correct)
                                } else if done >= goal {
                                    Button("Claim \(ach.gems) gems") {
                                        store.s.claimedAchievements.append(ach.id)
                                        store.s.gems += ach.gems
                                        SoundPlayer.shared.playFanfare(enabled: store.s.soundOn)
                                    }
                                    .font(Brand.font(14, .heavy)).foregroundStyle(.white)
                                    .padding(.horizontal, 12).frame(minHeight: 44)
                                    .background(Brand.gold).clipShape(Capsule())
                                }
                            }
                        }
                    }
                }.padding(20)
            }.navigationBarHidden(true)
        }
    }
}

// MARK: - Profile / settings
struct ProfileView: View {
    @EnvironmentObject var store: Store
    @State private var showReset = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    TopBar()
                    HStack(spacing: 14) {
                        CellMascot(mood: .happy, size: 76)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Medical student - Year \(store.s.year)").font(Brand.font(20, .heavy))
                            Text("\(Brand.subtitle)").font(Brand.font(13, .bold)).foregroundStyle(Brand.primary)
                                .environment(\.layoutDirection, .leftToRight)
                            Text("\(store.s.xp) XP - \(store.s.lessonsDone) lessons - \(store.accuracy)% accuracy")
                                .font(Brand.font(13, .semibold)).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    SectionTitle(text: "Shop")
                    Card {
                        VStack(spacing: 12) {
                            shopRow(icon: "heart.fill", color: Brand.heart,
                                    title: "Refill hearts", detail: "50 gems - you have \(store.s.gems)",
                                    enabled: store.s.gems >= 50 && store.s.hearts < 5) {
                                _ = store.buyHeartsWithGems()
                            }
                            Divider()
                            shopRow(icon: "snowflake", color: Brand.gem,
                                    title: "Streak freeze x\(store.s.streakFreezes)",
                                    detail: "100 gems - protects your streak for one missed day",
                                    enabled: store.s.gems >= 100) {
                                _ = store.buyFreeze()
                            }
                        }
                    }
                    SectionTitle(text: "Study settings")
                    Card {
                        VStack(spacing: 14) {
                            Stepper("Study year: \(store.s.year)", value: $store.s.year, in: 1...6)
                                .font(Brand.font(15, .bold))
                            HStack {
                                Text("Daily goal").font(Brand.font(15, .bold)); Spacer()
                                Picker("Daily goal", selection: $store.s.dailyGoalMinutes) {
                                    Text("5 min").tag(5); Text("10 min").tag(10); Text("15 min").tag(15)
                                }.pickerStyle(.segmented).frame(width: 170)
                            }
                            Divider()
                            Text("Your subjects").font(Brand.font(15, .heavy))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(subjectCatalog) { subj in
                                Toggle(isOn: Binding(
                                    get: { store.s.subjectIDs.contains(subj.id) },
                                    set: { on in
                                        if on { store.s.subjectIDs.append(subj.id) }
                                        else if store.s.subjectIDs.count > 1 {
                                            store.s.subjectIDs.removeAll { $0 == subj.id }
                                            if store.s.currentSubjectID == subj.id {
                                                store.s.currentSubjectID = store.s.subjectIDs.first ?? "anatomy"
                                            }
                                        }
                                    })) {
                                    Label(subj.english, systemImage: subj.icon)
                                        .font(Brand.font(15, .bold))
                                }.tint(Brand.primary)
                            }
                        }
                    }
                    SectionTitle(text: "App")
                    Card {
                        VStack(spacing: 14) {
                            Toggle(isOn: $store.s.soundOn) {
                                Label("Answer sounds", systemImage: "speaker.wave.2.fill").font(Brand.font(15, .bold))
                            }.tint(Brand.primary)
                            HStack {
                                Label("Appearance", systemImage: "moon.fill").font(Brand.font(15, .bold)); Spacer()
                                Picker("Appearance", selection: $store.s.theme) {
                                    Text("Auto").tag("auto"); Text("Light").tag("light"); Text("Dark").tag("dark")
                                }.pickerStyle(.segmented).frame(width: 200)
                            }
                            Toggle(isOn: Binding(get: { store.s.reminderOn },
                                                  set: { store.setReminder(on: $0) })) {
                                Label("Daily reminder at 7 PM", systemImage: "bell.fill").font(Brand.font(15, .bold))
                            }.tint(Brand.primary)
                        }
                    }
                    ChunkyButton(title: "Reset all progress", color: Brand.wrong, dark: Brand.wrongDark) {
                        showReset = true
                    }
                    Text("MedQuest is a local learning app with an original identity inspired by UMST Rwanda colors. Questions are for self-review and do not replace your university curriculum or official references.")
                        .font(Brand.font(12, .semibold)).foregroundStyle(.secondary)
                        .padding(.bottom, 24)
                }.padding(20)
            }
            .navigationBarHidden(true)
            .onAppear { nodePulse = true }
            .confirmationDialog("Reset all progress?", isPresented: $showReset, titleVisibility: .visible) {
                Button("Yes, reset everything", role: .destructive) { store.resetAll() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("You will permanently lose your XP, streak and completed lessons.") }
        }
    }
    private func shopRow(icon: String, color: Color, title: String, detail: String,
                         enabled: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(color).font(.system(size: 22)).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Brand.font(15, .heavy))
                Text(detail).font(Brand.font(12, .semibold)).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Buy", action: action)
                .font(Brand.font(14, .heavy)).foregroundStyle(.white)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(enabled ? Brand.primary : Color.gray.opacity(0.4))
                .clipShape(Capsule()).disabled(!enabled)
        }
    }
}

// MARK: - Onboarding + placement
struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var step = 0
    @State private var year = 1
    @State private var chosen: Set<String> = ["anatomy", "physiology"]
    @State private var goal = 10
    @State private var placement: LessonSession? = nil

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            if step == 0 {
                ShieldMark(size: 84)
                CellMascot(mood: .happy, size: 120)
                Text(Brand.appName).font(Brand.font(38, .heavy))
                Text("\(Brand.appName) · \(Brand.subtitle)").font(Brand.font(15, .bold))
                    .foregroundStyle(Brand.primary).environment(\.layoutDirection, .leftToRight)
                Text("Learn medicine in short daily lessons: a path, XP, streaks, and smart review of your mistakes.")
                    .font(Brand.font(16, .semibold)).multilineTextAlignment(.center)
                ChunkyButton(title: "Get started") { step = 1 }
            } else if step == 1 {
                SectionTitle(text: "Which study year are you in?")
                ForEach(1...6, id: \.self) { y in
                    OptionCard(text: "Year \(y)", state: year == y ? .selected : .idle) { year = y }
                }
                ChunkyButton(title: "Next") { step = 2 }
            } else if step == 2 {
                SectionTitle(text: "Choose your subjects")
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(subjectCatalog) { subj in
                            OptionCard(text: subj.english,
                                       state: chosen.contains(subj.id) ? .selected : .idle) {
                                if chosen.contains(subj.id) { if chosen.count > 1 { chosen.remove(subj.id) } }
                                else { chosen.insert(subj.id) }
                            }
                        }
                    }
                }
                ChunkyButton(title: "Next") { step = 3 }
            } else {
                SectionTitle(text: "Your daily goal")
                ForEach([5, 10, 15], id: \.self) { g in
                    OptionCard(text: "\(g) minutes a day", state: goal == g ? .selected : .idle) { goal = g }
                }
                ChunkyButton(title: "Placement test (8 questions)") { startPlacement() }
                ChunkyButton(title: "Skip and start from zero", color: Brand.ink, dark: .black) { finish(score: nil) }
            }
            Spacer()
        }
        .padding(24)
        .fullScreenCover(item: $placement, onDismiss: {
            placementScore = store.s.totalCorrect - correctBeforePlacement
            finish(score: placementScore)
        }) {
            LessonView(session: $0)
        }
    }
    @State private var placementScore: Int? = nil
    @State private var correctBeforePlacement = 0
    private func startPlacement() {
        let subj = subjectCatalog.first { chosen.contains($0.id) } ?? subjectCatalog[0]
        let questions = stride(from: 0, to: 32, by: 4).map { i in
            QuestionFactory.question(subject: subj, factIndex: i, kind: .termForDefinition,
                                     id: "placement-\(subj.id)-\(i)")
        }
        correctBeforePlacement = store.s.totalCorrect
        placementScore = nil
        placement = LessonSession(title: "Placement test", questions: questions,
                                  lessonID: nil, isTest: false, isReview: true)
    }
    private func finish(score: Int?) {
        store.s.year = year
        store.s.subjectIDs = Array(chosen)
        store.s.currentSubjectID = subjectCatalog.first { chosen.contains($0.id) }?.id ?? "anatomy"
        store.s.dailyGoalMinutes = goal
        if let score {
            store.s.placementDone = true
            // Strong placement (>=6/8) skips the intro lesson of each chosen
            // subject; 4-5 skips only the current subject's intro.
            let skipIDs: Set<String> = score >= 6 ? chosen
                : score >= 4 ? [store.s.currentSubjectID] : []
            for id in skipIDs {
                if let subj = subjectCatalog.first(where: { $0.id == id }) {
                    let first = subj.lessonID(unit: 0, lesson: 0)
                    if !store.s.completedLessons.contains(first) {
                        store.s.completedLessons.append(first)
                    }
                }
            }
        }
        store.s.onboarded = true
    }
}
