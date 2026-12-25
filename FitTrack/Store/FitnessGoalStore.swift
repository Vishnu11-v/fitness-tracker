import SwiftUI

@MainActor
final class FitnessGoalStore: ObservableObject {
    @Published var goals: [FitnessGoal] = [] {
        didSet {
            guard !isLoading else { return }
            save()
        }
    }

    @Published var backendURLString: String {
        didSet { userDefaults.set(backendURLString, forKey: AppConfiguration.backendURLKey) }
    }

    @Published var isSyncEnabled: Bool {
        didSet { userDefaults.set(isSyncEnabled, forKey: AppConfiguration.syncEnabledKey) }
    }

    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncDate: Date?
    @Published var errorMessage: String?
    @Published var syncStatusMessage: String?

    private let repository: GoalRepository
    private let userDefaults: UserDefaults
    private let apiClientFactory: (String) throws -> GoalAPIClientProtocol
    private var isLoading = false

    init(
        repository: GoalRepository = UserDefaultsGoalRepository(),
        userDefaults: UserDefaults = .standard,
        apiClientFactory: @escaping (String) throws -> GoalAPIClientProtocol = { try GoalAPIClient(baseURLString: $0) }
    ) {
        self.repository = repository
        self.userDefaults = userDefaults
        self.apiClientFactory = apiClientFactory
        self.backendURLString = userDefaults.string(forKey: AppConfiguration.backendURLKey)
            ?? AppConfiguration.defaultBackendURLString
        self.isSyncEnabled = userDefaults.bool(forKey: AppConfiguration.syncEnabledKey)
        load()
    }

    // MARK: - Computed Metrics

    var completedCount: Int {
        goals.filter(\.isCompleted).count
    }

    var completionRatio: Double {
        guard !goals.isEmpty else { return 0 }
        return Double(completedCount) / Double(goals.count)
    }

    var totalTargetMinutes: Int {
        goals.reduce(0) { $0 + $1.targetMinutes }
    }

    var completedCalories: Int {
        goals.filter(\.isCompleted).reduce(0) { $0 + $1.targetCalories }
    }

    var totalTargetCalories: Int {
        goals.reduce(0) { $0 + $1.targetCalories }
    }

    // MARK: - Local CRUD

    func toggleCompletion(for goal: FitnessGoal) {
        guard let idx = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[idx].isCompleted.toggle()
        let updated = goals[idx]
        if isSyncEnabled {
            Task { await syncMutation { _ = try await $0.toggleGoal(id: updated.id) } }
        }
    }

    func addGoal(_ goal: FitnessGoal) {
        goals.append(goal)
        if isSyncEnabled {
            Task { await syncMutation { _ = try await $0.createGoal(goal) } }
        }
    }

    func updateGoal(_ goal: FitnessGoal) {
        guard let idx = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[idx] = goal
        if isSyncEnabled {
            Task { await syncMutation { _ = try await $0.updateGoal(goal) } }
        }
    }

    func deleteGoal(at offsets: IndexSet) {
        let deletedIDs = offsets.map { goals[$0].id }
        goals.remove(atOffsets: offsets)
        if isSyncEnabled {
            Task {
                await syncMutation { client in
                    for id in deletedIDs {
                        try await client.deleteGoal(id: id)
                    }
                }
            }
        }
    }

    func deleteGoal(_ goal: FitnessGoal) {
        guard let idx = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        deleteGoal(at: IndexSet(integer: idx))
    }

    func resetDailyProgress() {
        for idx in goals.indices {
            goals[idx].isCompleted = false
        }
        if isSyncEnabled {
            Task { await syncMutation { _ = try await $0.resetDailyProgress() } }
        }
    }

    // MARK: - Optional Backend Sync

    func testConnection() async {
        isSyncing = true
        syncStatusMessage = nil
        errorMessage = nil
        defer { isSyncing = false }

        do {
            let client = try apiClientFactory(backendURLString)
            try await client.checkHealth()
            syncStatusMessage = "Connected to backend server."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pullFromServer() async {
        isSyncing = true
        syncStatusMessage = nil
        errorMessage = nil
        defer { isSyncing = false }

        do {
            let client = try apiClientFactory(backendURLString)
            let remoteGoals = try await client.fetchGoals()
            goals = remoteGoals
            lastSyncDate = Date()
            syncStatusMessage = "Pulled \(remoteGoals.count) goal(s) from server."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pushToServer() async {
        isSyncing = true
        syncStatusMessage = nil
        errorMessage = nil
        defer { isSyncing = false }

        do {
            let client = try apiClientFactory(backendURLString)
            let syncedGoals = try await client.replaceGoals(goals)
            lastSyncDate = Date()
            syncStatusMessage = "Pushed \(syncedGoals.count) goal(s) to server."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func syncMutation(_ operation: (GoalAPIClientProtocol) async throws -> Void) async {
        do {
            let client = try apiClientFactory(backendURLString)
            try await operation(client)
            lastSyncDate = Date()
        } catch {
            errorMessage = "Sync failed (saved locally): \(error.localizedDescription)"
        }
    }

    // MARK: - Persistence

    private func save() {
        do {
            try repository.saveGoals(goals)
        } catch {
            errorMessage = "Failed to save goals: \(error.localizedDescription)"
        }
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        do {
            if let stored = try repository.loadGoals() {
                goals = stored
            } else {
                goals = FitnessGoal.samples
                save()
            }
        } catch {
            // Preserve existing stored bytes instead of overwriting with samples.
            goals = []
            errorMessage = "Could not load saved goals: \(error.localizedDescription)"
        }
    }
}
