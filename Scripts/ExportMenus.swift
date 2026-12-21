import Foundation

@main
struct ExportMenus {
    static func main() throws {
        let examples = try WorkoutCatalog.all.filter { $0.variation == 0 }.map { plan in
            let row: [String: Any] = [
                "focus": plan.focus.title,
                "duration": plan.type.durationLabel,
                "rounds": plan.rounds,
                "exercises": plan.exercises.map { [$0.name, $0.target] }
            ]
            let data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
            return String(decoding: data, as: UTF8.self)
        }
        print("const menuExamples = [\n  " + examples.joined(separator: ",\n  ") + "\n];")
    }
}
