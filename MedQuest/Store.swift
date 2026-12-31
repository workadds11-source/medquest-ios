import Foundation
import SwiftUI
import UserNotifications

struct PlayerState: Codable {
    var onboarded = false
    var year = 1
    var subjectIDs: [String] = ["anatomy", "physiology"]
    var currentSubjectID = "anatomy"
    var dailyGoalMinutes = 10
    var xp = 0
    var gems = 20
    var hearts = 5
    var lastHeartRefill: Date = Date()
    var streak = 0
    var lastStudyDay: String = ""
    var streakFreezes = 0
    var completedLessons: [String] = []
    var claimedChests: [String] = []
    var claimedAchievements: [String] = []
    var mistakes: [String: Int] = [:]          // questionID -> wrong count
    var reviewDue: [String: Double] = [:]      // questionID -> due timestamp
    var dailyXP: [String: Int] = [:]
    var dailyMinutes: [String: Int] = [:]
    var weeklyXP: [String: Int] = [:]
    var totalAnswered = 0
    var totalCorrect = 0
    var lessonsDone = 0
    var perfectLessons = 0
    var soundOn = true
    var theme = "auto"                          // auto | light | dark
    var reminderOn = false
    var placementDone = false
}

@MainActor
final class Store: ObservableObject {
    @Published var s: PlayerState { didSet { save() } }
    private let key = "medquest.state.v1"
    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(PlayerState.self, from: data) {
            s = decoded
        } else { s = PlayerState() }
        refillHearts()
        applyStreakGap()
    }
    private func save() {
        if let data = try? JSONEncoder().encode(s) { UserDefaults.standard.set(data, forKey: key) }
    }
    var subjects: [Subject] { subjectCatalog.filter { s.subjectIDs.contains($0.id) } }
    var currentSubject: Subject {
        subjectCatalog.first { $0.id == s.currentSubjectID } ?? subjectCatalog[0]
    }
    static func dayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }
    static func weekKey(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(c.yearForWeekOfYear ?? 0)-W\(c.weekOfYear ?? 0)"
    }
    var todayXP: Int { s.dailyXP[Self.dayKey()] ?? 0 }
    var todayMinutes: Int { s.dailyMinutes[Self.dayKey()] ?? 0 }
    var weekXP: Int { s.weeklyXP[Self.weekKey()] ?? 0 }
    var accuracy: Int { s.totalAnswered == 0 ? 0 : Int(Double(s.totalCorrect) / Double(s.totalAnswered) * 100) }

    func refillHearts() {
        let elapsed = Date().timeIntervalSince(s.lastHeartRefill)
        let gained = Int(elapsed / (30 * 60))   // one heart per 30 minutes
        if gained > 0 && s.hearts < 5 {
            s.hearts = min(5, s.hearts + gained)
            s.lastHeartRefill = Date()
        }
    }
    func loseHeart() {
        if s.hearts == 5 { s.lastHeartRefill = Date() }
        s.hearts = max(0, s.hearts - 1)
    }
    @discardableResult
    func buyHeartsWithGems() -> Bool {
        guard s.gems >= 50 else { return false }
        s.gems -= 50; s.hearts = 5; return true
    }
    @discardableResult
    func buyFreeze() -> Bool {
        guard s.gems >= 100 else { return false }
        s.gems -= 100; s.streakFreezes += 1; return true
    }
    /// If yesterday was missed, consume a freeze or reset the streak.
    func applyStreakGap() {
        guard !s.lastStudyDay.isEmpty else { return }
        let cal = Calendar.current
        let today = Self.dayKey()
        let yesterday = Self.dayKey(cal.date(byAdding: .day, value: -1, to: Date()) ?? Date())
        if s.lastStudyDay != today && s.lastStudyDay != yesterday && s.streak > 0 {
            if s.streakFreezes > 0 {
                s.streakFreezes -= 1
                s.lastStudyDay = yesterday
            } else {
                s.streak = 0
            }
        }
    }
    func recordAnswer(questionID: String, correct: Bool) {
        s.totalAnswered += 1
        if correct {
            s.totalCorrect += 1
            // spaced repetition: next review in 3 days, mistakes cleared gradually
            s.reviewDue[questionID] = Date().addingTimeInterval(3 * 24 * 3600).timeIntervalSince1970
            if let m = s.mistakes[questionID] {
                if m <= 1 { s.mistakes.removeValue(forKey: questionID) } else { s.mistakes[questionID] = m - 1 }
            }
        } else {
            s.mistakes[questionID] = (s.mistakes[questionID] ?? 0) + 1
            s.reviewDue[questionID] = Date().addingTimeInterval(10 * 60).timeIntervalSince1970
        }
    }
    /// Returns XP earned.
    @discardableResult
    func completeLesson(id: String, perfect: Bool, seconds: Int, isTest: Bool) -> Int {
        let firstTime = !s.completedLessons.contains(id)
        if firstTime { s.completedLessons.append(id) }
        s.lessonsDone += 1
        if perfect { s.perfectLessons += 1 }
        var earned = perfect ? 15 : 10
        if isTest { earned += 5 }
        if !firstTime { earned = max(5, earned / 2) }
        addXP(earned)
        let minutes = max(1, Int((Double(seconds) / 60).rounded()))
        s.dailyMinutes[Self.dayKey(), default: 0] += minutes
        touchStreak()
        return earned
    }
    func addXP(_ amount: Int) {
        s.xp += amount
        s.dailyXP[Self.dayKey(), default: 0] += amount
        s.weeklyXP[Self.weekKey(), default: 0] += amount
    }
    func touchStreak() {
        let today = Self.dayKey()
        if s.lastStudyDay != today {
            s.streak += 1
            s.lastStudyDay = today
        }
    }
    func isCompleted(_ lessonID: String) -> Bool { s.completedLessons.contains(lessonID) }
    func isUnlocked(subject: Subject, unit: Int, lesson: Int) -> Bool {
        if unit == 0 && lesson == 0 { return true }
        let order: [(Int, Int)] = (0..<subject.units).flatMap { u in (0..<4).map { (u, $0) } }
        guard let idx = order.firstIndex(where: { $0.0 == unit && $0.1 == lesson }), idx > 0 else { return true }
        let prev = order[idx - 1]
        return isCompleted(subject.lessonID(unit: prev.0, lesson: prev.1))
    }
    @discardableResult
    func claimChest(subject: Subject, unit: Int) -> Int? {
        let chestID = "\(subject.id)-u\(unit)-chest"
        let lessonsDone = (0..<3).allSatisfy { isCompleted(subject.lessonID(unit: unit, lesson: $0)) }
        guard lessonsDone, !s.claimedChests.contains(chestID) else { return nil }
        s.claimedChests.append(chestID)
        s.gems += 30
        return 30
    }
    func chestAvailable(subject: Subject, unit: Int) -> Bool {
        (0..<3).allSatisfy { isCompleted(subject.lessonID(unit: unit, lesson: $0)) }
            && !s.claimedChests.contains("\(subject.id)-u\(unit)-chest")
    }
    func dueQuestionIDs() -> [String] {
        let now = Date().timeIntervalSince1970
        let due = s.reviewDue.filter { $0.value <= now }.map(\.key)
        return Array(Set(due + Array(s.mistakes.keys))).sorted()
    }
    func resetAll() { s = PlayerState() }

    func setReminder(on: Bool) {
        s.reminderOn = on
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["medquest.daily"])
        guard on else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "MedQuest"
            content.body = "Time for today's lesson! Keep your streak alive"
            content.sound = .default
            var comps = DateComponents(); comps.hour = 19; comps.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            center.add(UNNotificationRequest(identifier: "medquest.daily", content: content, trigger: trigger))
        }
    }
}

struct Achievement: Identifiable {
    let id: String; let title: String; let detail: String; let icon: String
    let gems: Int; let progress: (PlayerState) -> (Int, Int)
}
let achievements: [Achievement] = [
    .init(id: "first", title: "First step", detail: "Complete your first lesson", icon: "flag.fill", gems: 10) { (min($0.lessonsDone, 1), 1) },
    .init(id: "lessons10", title: "Hard-working student", detail: "Complete 10 lessons", icon: "book.fill", gems: 25) { (min($0.lessonsDone, 10), 10) },
    .init(id: "lessons50", title: "Medicine champion", detail: "Complete 50 lessons", icon: "trophy.fill", gems: 60) { (min($0.lessonsDone, 50), 50) },
    .init(id: "perfect5", title: "Flawless", detail: "5 perfect lessons", icon: "star.fill", gems: 30) { (min($0.perfectLessons, 5), 5) },
    .init(id: "streak7", title: "Week on fire", detail: "7-day streak", icon: "flame.fill", gems: 40) { (min($0.streak, 7), 7) },
    .init(id: "streak30", title: "Full month", detail: "30-day streak", icon: "flame.circle.fill", gems: 100) { (min($0.streak, 30), 30) },
    .init(id: "xp500", title: "Point collector", detail: "Earn 500 XP", icon: "bolt.fill", gems: 30) { (min($0.xp, 500), 500) },
    .init(id: "xp2000", title: "XP legend", detail: "Earn 2000 XP", icon: "crown.fill", gems: 80) { (min($0.xp, 2000), 2000) },
    .init(id: "correct200", title: "Sharp mind", detail: "200 correct answers", icon: "brain.head.profile", gems: 40) { (min($0.totalCorrect, 200), 200) },
]
