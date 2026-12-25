import Foundation

struct FitnessGoal: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var category: ActivityCategory
    var targetMinutes: Int
    var targetCalories: Int
    var isCompleted: Bool = false

    static let minuteRange = 1...1440
    static let calorieRange = 1...100_000

    static let samples: [FitnessGoal] = [
        FitnessGoal(
            title: "Morning Walk",
            category: .walking,
            targetMinutes: 30,
            targetCalories: 180,
            isCompleted: true
        ),
        FitnessGoal(
            title: "Evening Cycle",
            category: .cycling,
            targetMinutes: 45,
            targetCalories: 360,
            isCompleted: false
        ),
        FitnessGoal(
            title: "Tempo Run",
            category: .running,
            targetMinutes: 25,
            targetCalories: 300,
            isCompleted: false
        )
    ]
}

struct DailySummary: Codable, Equatable {
    let totalGoals: Int
    let completedGoals: Int
    let completionRatio: Double
    let totalTargetMinutes: Int
    let completedCalories: Int
    let totalTargetCalories: Int
}
