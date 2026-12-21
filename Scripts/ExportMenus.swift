import Foundation

@main
struct ExportMenus {
    struct Guide: Encodable, Equatable {
        let steps: [String]
        let tip: String
    }

    static func main() throws {
        var guides = [String: Guide]()
        let examples = try WorkoutCatalog.all.filter { $0.variation == 0 }.map { plan in
            for move in plan.exercises {
                let guide = Guide(steps: move.steps, tip: move.keyPoint)
                if let saved = guides[move.name] {
                    precondition(saved == guide, "同じ種目名で手順が異なります: \(move.name)")
                }
                guides[move.name] = guide
            }
            let row: [String: Any] = [
                "focus": plan.focus.title,
                "duration": plan.type.durationLabel,
                "rounds": plan.rounds,
                "exercises": plan.exercises.map { [$0.name, $0.target] }
            ]
            let data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
            return String(decoding: data, as: UTF8.self)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let instructions = try encoder.encode(guides)
        print("const exerciseGuides = " + String(decoding: instructions, as: UTF8.self) + ";")
        print("const menuExamples = [\n  " + examples.joined(separator: ",\n  ") + "\n];")
    }
}
