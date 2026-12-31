import Foundation

struct Fact { let term: String; let definition: String; let topic: String }
struct Subject: Identifiable {
    let id: String; let name: String; let english: String
    let icon: String; let source: String; let facts: [Fact]
    var units: Int { 2 }
    func lessonID(unit: Int, lesson: Int) -> String { "\(id)-u\(unit)-l\(lesson)" }
    /// lesson 0,1 = new facts; 2 = mixed review; 3 = end-of-unit test
    func factsFor(unit: Int, lesson: Int) -> [Fact] {
        let base = unit * 16
        switch lesson {
        case 0: return Array(facts[base..<(base+8)])
        case 1: return Array(facts[(base+8)..<(base+16)])
        case 2: return stride(from: base, to: base+16, by: 2).map { facts[$0] }
        default: return stride(from: base+1, to: base+16, by: 2).map { facts[$0] }
        }
    }
    func lessonTitle(unit: Int, lesson: Int) -> String {
        let topics = factsFor(unit: unit, lesson: lesson).map(\.topic)
        switch lesson {
        case 3: return "End-of-unit test"
        case 2: return "Mixed review"
        default: return topics.first ?? english
        }
    }
}

enum QuestionKind: String { case mcq, termForDefinition, trueFalse, fillBlank, caseVignette, matching }

struct Question: Identifiable {
    let id: String
    let kind: QuestionKind
    let prompt: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    let source: String
    let term: String
    var pairs: [(String, String)] = []
}

/// Deterministic shuffle so a lesson is stable across launches.
func seededShuffle<T>(_ items: [T], seed: String) -> [T] {
    var result = items
    var state: UInt64 = 1469598103934665603
    for b in seed.utf8 { state = (state ^ UInt64(b)) &* 1099511628211 }
    func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state >> 33 }
    if result.count > 1 {
        for i in stride(from: result.count - 1, through: 1, by: -1) {
            result.swapAt(i, Int(next() % UInt64(i + 1)))
        }
    }
    return result
}

enum QuestionFactory {
    static let kinds: [QuestionKind] = [.mcq, .termForDefinition, .trueFalse, .fillBlank,
                                        .caseVignette, .matching, .mcq, .termForDefinition]
    static func questions(subject: Subject, unit: Int, lesson: Int) -> [Question] {
        let facts = subject.factsFor(unit: unit, lesson: lesson)
        return facts.enumerated().map { idx, fact in
            make(subject: subject, fact: fact, kind: kinds[idx % kinds.count],
                 id: "\(subject.lessonID(unit: unit, lesson: lesson))-q\(idx)")
        }
    }
    static func question(subject: Subject, factIndex: Int, kind: QuestionKind, id: String) -> Question {
        make(subject: subject, fact: subject.facts[factIndex % subject.facts.count], kind: kind, id: id)
    }
    private static func distractors(subject: Subject, fact: Fact, count: Int, seed: String) -> [Fact] {
        seededShuffle(subject.facts.filter { $0.term != fact.term }, seed: seed).prefix(count).map { $0 }
    }
    private static func make(subject: Subject, fact: Fact, kind: QuestionKind, id: String) -> Question {
        let src = "\(subject.source) · \(fact.topic)"
        let expl = "\(fact.term): \(fact.definition)."
        let others = distractors(subject: subject, fact: fact, count: 3, seed: id)
        switch kind {
        case .mcq:
            let opts = seededShuffle([fact.definition] + others.map(\.definition), seed: id + "o")
            return Question(id: id, kind: kind, prompt: "What does \(fact.term) mean?",
                            options: opts, correctIndex: opts.firstIndex(of: fact.definition) ?? 0,
                            explanation: expl, source: src, term: fact.term)
        case .termForDefinition, .fillBlank:
            let opts = seededShuffle([fact.term] + others.map(\.term), seed: id + "o")
            let prompt = kind == .fillBlank
                ? "Fill in the blank: ____ is \(fact.definition)."
                : "Which term matches this description?\n\(fact.definition)"
            return Question(id: id, kind: kind, prompt: prompt, options: opts,
                            correctIndex: opts.firstIndex(of: fact.term) ?? 0,
                            explanation: expl, source: src, term: fact.term)
        case .trueFalse:
            let isTrue = seededShuffle([true, false], seed: id).first ?? true
            let shown = isTrue ? fact.definition : (others.first?.definition ?? fact.definition)
            return Question(id: id, kind: kind,
                            prompt: "True or false?\n\(fact.term): \(shown).",
                            options: ["True", "False"], correctIndex: isTrue ? 0 : 1,
                            explanation: expl, source: src, term: fact.term)
        case .caseVignette:
            let opts = seededShuffle([fact.term] + others.map(\.term), seed: id + "o")
            return Question(id: id, kind: kind,
                            prompt: "Short case: a medical student is revising \(fact.topic). The closest description is: \(fact.definition). Which term is it?",
                            options: opts, correctIndex: opts.firstIndex(of: fact.term) ?? 0,
                            explanation: expl, source: src, term: fact.term)
        case .matching:
            var pairs: [(String, String)] = [(fact.term, fact.definition)]
            for o in others { pairs.append((o.term, o.definition)) }
            return Question(id: id, kind: kind, prompt: "Match each term with its correct description:",
                            options: [], correctIndex: 0, explanation: expl,
                            source: src, term: fact.term, pairs: pairs)
        }
    }
}
