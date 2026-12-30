import SwiftUI

// MARK: - Stress state

enum AutonomicState: String {
    case calm = "Calm"
    case elevated = "Elevated"
    case spike = "Stress spike"

    static func classify(heartRate: Double, hrv: Double) -> AutonomicState {
        if heartRate >= 108 || hrv <= 32 { return .spike }
        if heartRate >= 88 || hrv <= 48 { return .elevated }
        return .calm
    }

    var headline: String {
        switch self {
        case .calm: return "Steady and focused"
        case .elevated: return "A little wound up"
        case .spike: return "Stress spike"
        }
    }

    var guidance: String {
        switch self {
        case .calm: return "Heart rate and HRV look steady. A good moment to study."
        case .elevated: return "Your body is getting activated. A two-minute reset now keeps it from building."
        case .spike: return "Your heart rate jumped. Slow your exhale. A reset takes two minutes."
        }
    }

    var color: Color {
        switch self {
        case .calm: return Color(red: 0.55, green: 0.80, blue: 0.66)
        case .elevated: return Color(red: 0.88, green: 0.74, blue: 0.45)
        case .spike: return Color(red: 0.92, green: 0.42, blue: 0.42)
        }
    }
}

// MARK: - Breathing

enum BreathPhase {
    case inhale, hold, exhale, rest

    var title: String {
        switch self {
        case .inhale: return "Breathe in"
        case .hold: return "Hold"
        case .exhale: return "Breathe out"
        case .rest: return "Rest"
        }
    }
}

enum BreathingProtocol: String, CaseIterable, Identifiable {
    case sigh = "Physiological sigh"
    case box = "Box breathing"
    case relax = "4-7-8 breathing"
    case coherence = "Coherent breathing"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .sigh: return "Sigh"
        case .box: return "Box"
        case .relax: return "4-7-8"
        case .coherence: return "Coherent"
        }
    }

    /// Durations of inhale, hold, exhale, hold (seconds). Zero = skipped.
    var stages: [Double] {
        switch self {
        case .sigh: return [4.0, 1.5, 8.0, 0.0]
        case .box: return [4.0, 4.0, 4.0, 4.0]
        case .relax: return [4.0, 7.0, 8.0, 0.0]
        case .coherence: return [5.5, 0.0, 5.5, 0.0]
        }
    }

    var summary: String {
        switch self {
        case .sigh: return "Two short inhales, one long exhale. The fastest way to bring your heart rate down."
        case .box: return "Even four-count rhythm. Steadies you when you're under pressure."
        case .relax: return "Long hold, slow exhale. Good the night before an exam."
        case .coherence: return "About 5.5 breaths a minute, the pace that tends to raise HRV."
        }
    }
}

// MARK: - Navigation and settings

enum AppTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case breathe = "Breathe"
    case ground = "Ground"
    case log = "History"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .today: return "waveform.path.ecg"
        case .breathe: return "wind"
        case .ground: return "circle.grid.cross"
        case .log: return "list.bullet.rectangle"
        }
    }

    var subtitle: String {
        switch self {
        case .today: return "How your body is doing"
        case .breathe: return "Paced breathing"
        case .ground: return "Come back to the room"
        case .log: return "Your record, in plain words"
        }
    }
}

enum DataSource: String, CaseIterable, Identifiable {
    case health
    case demo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .health: return "Apple Health"
        case .demo: return "Demo data"
        }
    }
}

enum ResetStep: Int {
    case breathe, ground, summary
}

enum GroundingPrompt {
    static func full(_ step: Int) -> String {
        switch step {
        case 1: return "Name 5 things you can see right now."
        case 2: return "Notice 4 things you can physically feel."
        case 3: return "Listen for 3 sounds around you."
        case 4: return "Notice 2 things you can smell."
        default: return "Name 1 thing you already know well for this exam."
        }
    }

    static func short(_ step: Int) -> String {
        switch step {
        case 1: return "5 things you see"
        case 2: return "4 things you feel"
        case 3: return "3 sounds you hear"
        case 4: return "2 things you smell"
        default: return "1 thing you know well"
        }
    }
}
