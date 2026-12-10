enum Entitlement: String, Equatable, Sendable {
    case free
    case full
}

func availableCars(for entitlement: Entitlement) -> [CarID] {
    switch entitlement {
    case .free:
        return [.bear]
    case .full:
        return CarID.allCases
    }
}

func availableTracks(for entitlement: Entitlement) -> [TrackID] {
    switch entitlement {
    case .free:
        return [.sunnyTown]
    case .full:
        return TrackID.allCases
    }
}

/// Whether the picker may select this car. Kept as a plain function so the
/// picker, the model and the tests all share exactly one rule.
func canSelect(car: CarID, entitlement: Entitlement) -> Bool {
    availableCars(for: entitlement).contains(car)
}

/// Whether the picker may select this circuit. Snow Town is a paid circuit,
/// so the free tier falls back to Sunny Town.
func canSelect(track: TrackID, entitlement: Entitlement) -> Bool {
    availableTracks(for: entitlement).contains(track)
}

func trophyEarned(bestStars: Int, entitlement: Entitlement) -> Bool {
    bestStars >= 3 && entitlement == .full
}
