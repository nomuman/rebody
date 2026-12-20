import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum CoachMessageSource: String, Codable, Equatable {
    case onDevice
    case fallback
    case safety
}

struct LocalCoachResult: Equatable {
    let message: String
    let source: CoachMessageSource
}

enum LocalCoachService {
    static func makeMessage(
        state: DailyState,
        plan: WorkoutPlan,
        records: [WorkoutRecord]
    ) async -> LocalCoachResult {
        let fallback = LocalCoachMessage.make(state: state, plan: plan)

        guard state.bodyStatus != .pain else {
            return LocalCoachResult(
                message: fallback,
                source: .safety
            )
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
            let session = LanguageModelSession(instructions: instructions)
            do {
                let response = try await session.respond(to: prompt(state: state, plan: plan, records: records))
                if let message = safeMessage(response.content) {
                    return LocalCoachResult(message: message, source: .onDevice)
                }
            } catch {
            }
        }
        #endif

        return LocalCoachResult(message: fallback, source: .fallback)
    }

    private static let instructions = """
    あなたはRe:BodyのiPhone内AIコーチです。
    最初の種目に取りかかる人へ、手順や回数の確認など今できる具体的な行動を一つ伝えてください。
    入力された状態と最近の実行履歴だけを使い、人格を評価しないでください。
    痛みの診断や治療、無理な運動、食事や体重の断定はしないでください。
    種目や回数、時間を変更せず、効果を約束する表現や比喩を避けてください。
    70文字以内の日本語で「しましょう。」または「してください。」で終わる文を一つだけ返してください。
    """

    private static func prompt(state: DailyState, plan: WorkoutPlan, records: [WorkoutRecord]) -> String {
        let recent = records
            .sorted { $0.completedAt > $1.completedAt }
            .prefix(8)
            .map { record in
                "\(record.sessionType.rawValue),\(record.durationMinutes)分"
            }
            .joined(separator: " / ")

        return """
        今日の状態:
        目的: \(state.focus.title)
        使える時間: \(state.availableMinutes)分
        疲れ具合: \(state.energy.title)
        身体の状態: \(state.bodyStatus.title)
        中断の可能性: \(state.interruptionRisk ? "あり" : "なし")
        提案メニュー: \(plan.title)
        最初の種目: \(plan.exercises.first?.name ?? "未定")
        最近の実行: \(recent.isEmpty ? "まだ記録なし" : recent)

        最初の種目を始める前に、何を確認しますか。
        """
    }

    static func safeMessage(_ value: String) -> String? {
        let message = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard message.count <= 70,
              message.hasSuffix("ましょう。") || message.hasSuffix("ください。"),
              message.dropLast().rangeOfCharacter(from: CharacterSet(charactersIn: "。！？!?\r\n")) == nil else {
            return nil
        }

        let excluded = ["診断", "治療", "薬を", "薬の", "医師になりすます", "更新", "必ず", "絶対"]
        guard !excluded.contains(where: message.contains) else { return nil }
        return message
    }
}

enum LocalCoachMessage {
    static func make(state: DailyState, plan: WorkoutPlan) -> String {
        if state.bodyStatus == .pain {
            return "痛みがある日は、運動を休む日にしましょう。"
        }

        if state.availableMinutes <= 2 || state.energy == .low {
            return "今日は2分。2種目を1周したら終了です。"
        }

        if state.interruptionRisk {
            return "途中で止まっても大丈夫。\(plan.type.durationLabel)のうち、まず1周を丁寧に進めましょう。"
        }

        if plan.type == .extended {
            return "今日は3周です。まずは1種目目の動きを確認しましょう。"
        }

        if plan.type == .standard {
            return "今日は10分。2周をフォーム優先で行い、最後に2〜3回余裕が残る強さで続けましょう。"
        }

        switch state.focus {
        case .appearance:
            return "お腹に力を入れながら、最初の種目をゆっくり始めましょう。"
        case .upperBody:
            return "最初の種目は胸と腕の動きを確かめながら進めましょう。"
        case .ability:
            return "身体が揺れないように、足元を確かめて始めましょう。"
        case .balanced:
            return "最初の種目の手順と回数を確認しましょう。"
        }
    }
}
