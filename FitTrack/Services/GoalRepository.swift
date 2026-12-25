import Foundation

protocol GoalRepository {
    func loadGoals() throws -> [FitnessGoal]?
    func saveGoals(_ goals: [FitnessGoal]) throws
}

final class UserDefaultsGoalRepository: GoalRepository {
    private let userDefaults: UserDefaults
    private let storageKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = AppConfiguration.defaultStorageKey
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
    }

    func loadGoals() throws -> [FitnessGoal]? {
        guard let data = userDefaults.data(forKey: storageKey) else {
            return nil
        }
        return try decoder.decode([FitnessGoal].self, from: data)
    }

    func saveGoals(_ goals: [FitnessGoal]) throws {
        let data = try encoder.encode(goals)
        userDefaults.set(data, forKey: storageKey)
    }
}
