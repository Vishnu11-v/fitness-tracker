import SwiftUI

struct DailySummaryCard: View {
    @ObservedObject var store: FitnessGoalStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Today's Progress")
                        .font(.headline)
                    Text("\(store.completedCount) of \(store.goals.count) goals completed")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                ZStack {
                    Circle()
                        .stroke(.quaternary, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: store.completionRatio)
                        .stroke(.green, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.35), value: store.completionRatio)
                    Text("\(Int((store.completionRatio * 100).rounded()))%")
                        .font(.caption.bold())
                }
                .frame(width: 56, height: 56)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Completion progress")
                .accessibilityValue("\(Int((store.completionRatio * 100).rounded())) percent")
            }

            HStack(spacing: 12) {
                MetricPill(label: "Target Time", value: "\(store.totalTargetMinutes) min")
                MetricPill(
                    label: "Calories",
                    value: "\(store.completedCalories)/\(store.totalTargetCalories) kcal"
                )
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .padding(.vertical, 6)
    }
}

#Preview {
    DailySummaryCard(store: FitnessGoalStore())
        .padding()
        .background(Color(.systemGroupedBackground))
}
