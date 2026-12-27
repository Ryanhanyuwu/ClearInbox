enum FilteringPreset: Int, CaseIterable {
    case conservative, balanced, aggressive

    var name: String {
        switch self {
        case .conservative: return "Conservative"
        case .balanced: return "Balanced"
        case .aggressive: return "Aggressive"
        }
    }

    var guidance: String {
        switch self {
        case .conservative: return "Requires stronger spam evidence to reduce false alarms."
        case .balanced: return "Uses a middle threshold for everyday filtering."
        case .aggressive: return "Flags more messages and may catch legitimate texts."
        }
    }
}

extension Policy {
    var preset: FilteringPreset {
        get { FilteringPreset(rawValue: sensitivity) ?? .balanced }
        set { sensitivity = newValue.rawValue }
    }

    var flagsOffers: Bool { flagPromotions ?? (preset == .aggressive) }
}
