import SwiftUI

struct GoalFormSheet: View {
    enum Mode {
        case create
        case edit(FitnessGoal)

        var title: String {
            switch self {
            case .create: return "New Goal"
            case .edit: return "Edit Goal"
            }
        }
    }

    let mode: Mode
    let onSave: (FitnessGoal) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var category: ActivityCategory
    @State private var minutesText: String
    @State private var caloriesText: String
    @State private var errorMessage: String?

    private let existingID: UUID?
    private let existingCompleted: Bool

    init(mode: Mode, onSave: @escaping (FitnessGoal) -> Void) {
        self.mode = mode
        self.onSave = onSave

        switch mode {
        case .create:
            _title = State(initialValue: "")
            _category = State(initialValue: .walking)
            _minutesText = State(initialValue: "30")
            _caloriesText = State(initialValue: "200")
            existingID = nil
            existingCompleted = false
        case .edit(let goal):
            _title = State(initialValue: goal.title)
            _category = State(initialValue: goal.category)
            _minutesText = State(initialValue: String(goal.targetMinutes))
            _caloriesText = State(initialValue: String(goal.targetCalories))
            existingID = goal.id
            existingCompleted = goal.isCompleted
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal Details") {
                    TextField("Title (e.g., Core Circuit)", text: $title)
                        .submitLabel(.done)
                    Picker("Category", selection: $category) {
                        ForEach(ActivityCategory.allCases) { item in
                            Label(item.rawValue, systemImage: item.symbol).tag(item)
                        }
                    }
                }

                Section("Targets") {
                    TextField("Minutes (1 - 1440)", text: $minutesText)
                        .keyboardType(.numberPad)
                    TextField("Calories (1 - 100000)", text: $caloriesText)
                        .keyboardType(.numberPad)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(mode.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveGoal() }
                }
            }
        }
    }

    private func saveGoal() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            errorMessage = "Please enter a goal title."
            return
        }

        let trimmedMinutes = minutesText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let minutes = Int(trimmedMinutes), FitnessGoal.minuteRange.contains(minutes) else {
            errorMessage = "Minutes must be between 1 and 1440."
            return
        }

        let trimmedCalories = caloriesText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let calories = Int(trimmedCalories), FitnessGoal.calorieRange.contains(calories) else {
            errorMessage = "Calories must be between 1 and 100000."
            return
        }

        let goal = FitnessGoal(
            id: existingID ?? UUID(),
            title: trimmedTitle,
            category: category,
            targetMinutes: minutes,
            targetCalories: calories,
            isCompleted: existingCompleted
        )
        onSave(goal)
        dismiss()
    }
}

#Preview {
    GoalFormSheet(mode: .create) { _ in }
}
