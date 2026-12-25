import XCTest
@testable import FitTrack

@MainActor
final class FitnessGoalStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "FitTrackTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testLoadsSampleGoalsWhenStorageIsEmpty() {
        let repo = InMemoryGoalRepository(storedGoals: nil)
        let store = FitnessGoalStore(repository: repo, userDefaults: defaults)

        XCTAssertEqual(store.goals, FitnessGoal.samples)
        XCTAssertEqual(store.completedCount, 1)
        XCTAssertEqual(store.totalTargetMinutes, 100)
        XCTAssertEqual(store.completedCalories, 180)
        XCTAssertEqual(store.totalTargetCalories, 840)
        XCTAssertEqual(store.completionRatio, 1.0 / 3.0, accuracy: 0.0001)
    }

    func testLoadsCorruptedStorageWithoutOverwritingExistingData() {
        let repo = InMemoryGoalRepository(shouldThrowOnLoad: true)
        let store = FitnessGoalStore(repository: repo, userDefaults: defaults)

        XCTAssertTrue(store.goals.isEmpty)
        XCTAssertEqual(repo.saveCallCount, 0)
        XCTAssertNotNil(store.errorMessage)
    }

    func testAddToggleUpdateDeleteAndResetGoals() {
        let repo = InMemoryGoalRepository(storedGoals: [])
        let store = FitnessGoalStore(repository: repo, userDefaults: defaults)

        let goal = FitnessGoal(
            title: "Core Circuit",
            category: .strength,
            targetMinutes: 20,
            targetCalories: 150,
            isCompleted: false
        )

        store.addGoal(goal)
        XCTAssertEqual(store.goals.count, 1)
        XCTAssertEqual(store.completionRatio, 0)

        store.toggleCompletion(for: goal)
        XCTAssertTrue(store.goals[0].isCompleted)
        XCTAssertEqual(store.completedCalories, 150)
        XCTAssertEqual(store.completionRatio, 1.0, accuracy: 0.0001)

        var updated = store.goals[0]
        updated.title = "Core & Mobility"
        updated.targetMinutes = 35
        store.updateGoal(updated)
        XCTAssertEqual(store.goals[0].title, "Core & Mobility")
        XCTAssertEqual(store.totalTargetMinutes, 35)

        store.resetDailyProgress()
        XCTAssertEqual(store.completedCount, 0)
        XCTAssertEqual(store.completedCalories, 0)

        store.deleteGoal(at: IndexSet(integer: 0))
        XCTAssertTrue(store.goals.isEmpty)
        XCTAssertEqual(store.completionRatio, 0)
    }

    func testPullAndPushSyncWithMockClient() async {
        let repo = InMemoryGoalRepository(storedGoals: [])
        let remoteGoal = FitnessGoal(
            title: "Hill Sprints",
            category: .running,
            targetMinutes: 25,
            targetCalories: 320,
            isCompleted: true
        )
        let mockClient = MockGoalAPIClient(goals: [remoteGoal])
        let store = FitnessGoalStore(
            repository: repo,
            userDefaults: defaults,
            apiClientFactory: { _ in mockClient }
        )

        await store.pullFromServer()
        XCTAssertEqual(store.goals, [remoteGoal])
        XCTAssertNotNil(store.lastSyncDate)
        XCTAssertNil(store.errorMessage)

        let localGoal = FitnessGoal(
            title: "Recovery Walk",
            category: .walking,
            targetMinutes: 15,
            targetCalories: 90,
            isCompleted: false
        )
        store.addGoal(localGoal)
        await store.pushToServer()
        XCTAssertEqual(mockClient.goals.count, 2)
    }
}

// MARK: - Test Doubles

private final class InMemoryGoalRepository: GoalRepository {
    var storedGoals: [FitnessGoal]?
    var shouldThrowOnLoad: Bool
    private(set) var saveCallCount = 0

    init(storedGoals: [FitnessGoal]? = nil, shouldThrowOnLoad: Bool = false) {
        self.storedGoals = storedGoals
        self.shouldThrowOnLoad = shouldThrowOnLoad
    }

    func loadGoals() throws -> [FitnessGoal]? {
        if shouldThrowOnLoad {
            throw NSError(domain: "FitTrackTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Corrupt data"])
        }
        return storedGoals
    }

    func saveGoals(_ goals: [FitnessGoal]) throws {
        saveCallCount += 1
        storedGoals = goals
    }
}

private final class MockGoalAPIClient: GoalAPIClientProtocol {
    var goals: [FitnessGoal]

    init(goals: [FitnessGoal]) {
        self.goals = goals
    }

    func checkHealth() async throws {}
    func fetchGoals() async throws -> [FitnessGoal] { goals }

    func replaceGoals(_ goals: [FitnessGoal]) async throws -> [FitnessGoal] {
        self.goals = goals
        return goals
    }

    func createGoal(_ goal: FitnessGoal) async throws -> FitnessGoal {
        goals.append(goal)
        return goal
    }

    func updateGoal(_ goal: FitnessGoal) async throws -> FitnessGoal {
        if let idx = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[idx] = goal
        }
        return goal
    }

    func toggleGoal(id: UUID) async throws -> FitnessGoal {
        guard let idx = goals.firstIndex(where: { $0.id == id }) else {
            throw GoalAPIError.serverError(statusCode: 404, message: "Not found")
        }
        goals[idx].isCompleted.toggle()
        return goals[idx]
    }

    func deleteGoal(id: UUID) async throws {
        goals.removeAll { $0.id == id }
    }

    func resetDailyProgress() async throws -> [FitnessGoal] {
        goals = goals.map {
            var copy = $0
            copy.isCompleted = false
            return copy
        }
        return goals
    }

    func fetchSummary() async throws -> DailySummary {
        let completed = goals.filter(\.isCompleted)
        return DailySummary(
            totalGoals: goals.count,
            completedGoals: completed.count,
            completionRatio: goals.isEmpty ? 0 : Double(completed.count) / Double(goals.count),
            totalTargetMinutes: goals.reduce(0) { $0 + $1.targetMinutes },
            completedCalories: completed.reduce(0) { $0 + $1.targetCalories },
            totalTargetCalories: goals.reduce(0) { $0 + $1.targetCalories }
        )
    }
}
