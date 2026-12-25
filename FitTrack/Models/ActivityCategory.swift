import SwiftUI

enum ActivityCategory: String, CaseIterable, Codable, Identifiable {
    case walking = "Walking"
    case cycling = "Cycling"
    case running = "Running"
    case strength = "Strength"
    case cardio = "Cardio"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .walking: return "figure.walk"
        case .cycling: return "bicycle"
        case .running: return "figure.run"
        case .strength: return "dumbbell.fill"
        case .cardio: return "heart.circle.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .walking: return .green
        case .cycling: return .blue
        case .running: return .orange
        case .strength: return .purple
        case .cardio: return .red
        }
    }
}
