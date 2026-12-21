import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum LocalCoachService {
    static func pick(_ response: String, from options: [String]) -> String? {
        let text = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let number = Int(text), number > 0, number <= options.count, String(number) == text else { return nil }
        return options[number - 1]
    }

    static func next(from options: [String], hasRecord: Bool) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), options.count > 1, SystemLanguageModel.default.isAvailable {
            let session = LanguageModelSession(instructions: "運動を始める前に見るヒントを一つ選び、候補の番号だけを半角数字で返してください。")
            let priority = hasRecord ? "動きの注意点を優先" : "最初の姿勢を優先"
            let choices = options.enumerated().map { "\($0.offset + 1) \($0.element)" }.joined(separator: "\n")
            if let response = try? await session.respond(to: priority + "\n" + choices),
               let hint = pick(response.content, from: options) {
                return hint
            }
        }
        #endif
        return options.first
    }
}

enum LocalCoachMessage {
    static func options(state: DailyState, plan: WorkoutPlan) -> [String] {
        var hints = [make(state: state, plan: plan)]
        guard state.bodyStatus != .pain, let first = plan.exercises.first else { return hints }
        if let setup = first.steps.first, !hints.contains(setup) { hints.append(setup) }
        if !hints.contains(first.keyPoint) { hints.append(first.keyPoint) }
        return hints
    }

    static func make(state: DailyState, plan: WorkoutPlan) -> String {
        if state.bodyStatus == .pain {
            return "痛みがある日は運動を休む日です。"
        }
        if state.availableMinutes <= 2 || state.energy == .low {
            return "今日は2分。2種目を1周したら「完了して記録」を押します。"
        }
        if state.interruptionRisk {
            return "「中断」で「後で続ける」を選ぶと、今の種目から再開できます。"
        }
        guard let first = plan.exercises.first else { return "" }
        return first.keyPoint
    }
}
