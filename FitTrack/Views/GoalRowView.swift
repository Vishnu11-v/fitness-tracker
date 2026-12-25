import SwiftUI

struct GoalRowView: View {
    let goal: FitnessGoal
    let onToggle: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: goal.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(goal.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(goal.isCompleted ? "Mark \(goal.title) incomplete" : "Mark \(goal.title) complete")

            Image(systemName: goal.category.symbol)
                .foregroundStyle(goal.category.accentColor)
                .frame(width: 24)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(goal.title)
                    .font(.body.weight(.medium))
                    .strikethrough(goal.isCompleted)
                    .foregroundStyle(goal.isCompleted ? .secondary : .primary)
                Text("\(goal.category.rawValue) · \(goal.targetMinutes) min · \(goal.targetCalories) kcal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Edit", action: onEdit)
                .font(.caption)
                .buttonStyle(.bordered)
                .accessibilityLabel("Edit \(goal.title)")
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    List {
        GoalRowView(goal: FitnessGoal.samples[0], onToggle: {}, onEdit: {})
        GoalRowView(goal: FitnessGoal.samples[1], onToggle: {}, onEdit: {})
    }
}
