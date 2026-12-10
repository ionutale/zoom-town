enum Entitlement: Equatable, Sendable {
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

func trophyEarned(bestStars: Int, entitlement: Entitlement) -> Bool {
    bestStars >= 3 && entitlement == .full
}
