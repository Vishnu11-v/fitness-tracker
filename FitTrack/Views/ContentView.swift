import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: FitnessGoalStore
    @State private var showAddSheet = false
    @State private var showSyncSheet = false
    @State private var showResetConfirmation = false
    @State private var editingGoal: FitnessGoal?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DailySummaryCard(store: store)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section("Daily Goals") {
                    if store.goals.isEmpty {
                        ContentUnavailableView(
                            "No Goals Yet",
                            systemImage: "figure.run",
                            description: Text("Tap + to add your first daily fitness goal.")
                        )
                    } else {
                        ForEach(store.goals) { goal in
                            GoalRowView(
                                goal: goal,
                                onToggle: { store.toggleCompletion(for: goal) },
                                onEdit: { editingGoal = goal }
                            )
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    store.toggleCompletion(for: goal)
                                } label: {
                                    Label(
                                        goal.isCompleted ? "Undo" : "Complete",
                                        systemImage: goal.isCompleted ? "arrow.uturn.backward" : "checkmark"
                                    )
                                }
                                .tint(goal.isCompleted ? .orange : .green)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    store.deleteGoal(goal)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    editingGoal = goal
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                        }
                        .onDelete(perform: store.deleteGoal)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("FitTrack")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") {
                        showResetConfirmation = true
                    }
                    .disabled(store.completedCount == 0)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showSyncSheet = true
                    } label: {
                        Image(systemName: store.isSyncEnabled ? "icloud.fill" : "icloud")
                    }
                    .accessibilityLabel("Sync settings")

                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel("Add goal")
                }
            }
            .confirmationDialog(
                "Reset today's progress?",
                isPresented: $showResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset All Completed Goals", role: .destructive) {
                    store.resetDailyProgress()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This marks all \(store.completedCount) completed goal(s) as incomplete.")
            }
            .sheet(isPresented: $showAddSheet) {
                GoalFormSheet(mode: .create) { newGoal in
                    store.addGoal(newGoal)
                }
            }
            .sheet(isPresented: $showSyncSheet, onDismiss: {
                store.errorMessage = nil
                store.syncStatusMessage = nil
            }) {
                SyncSettingsSheet(store: store)
            }
            .sheet(item: $editingGoal) { goal in
                GoalFormSheet(mode: .edit(goal)) { updatedGoal in
                    store.updateGoal(updatedGoal)
                }
            }
            .alert(
                "Something Went Wrong",
                isPresented: Binding(
                    get: { store.errorMessage != nil && !showSyncSheet },
                    set: { if !$0 { store.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    store.errorMessage = nil
                }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(FitnessGoalStore())
}
