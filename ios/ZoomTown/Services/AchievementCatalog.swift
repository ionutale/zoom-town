import Foundation

/// The seven Game Center achievements from `SPEC.md` section 6.6.
///
/// The raw values are the App Store Connect identifiers and must never change:
/// the titles, descriptions and images live in App Store Connect, so the app
/// only knows the stable ids.
enum AchievementID: String, CaseIterable, Sendable {
    case firstRace = "zt.first_race"
    case eightBalloons = "zt.eight_balloons"
    case threeStars = "zt.three_stars"
    case snowDay = "zt.snow_day"
    case snowPerfect = "zt.snow_perfect"
    case snowplowRider = "zt.snowplow_rider"
    case trophy = "zt.trophy"
}

/// The Game Center ids the app reports against. One best-stars leaderboard, no
/// per-track leaderboards.
enum AchievementCatalog {
    static let leaderboardID = "zoomtown.beststars"

    /// Eight balloons is the two-star result (`StarRules.twoStarBalloons`); the
    /// badge is named for the balloons, not the stars.
    static let balloonsForEight = 8

    static let all = AchievementID.allCases
}

/// One finished race, reduced to the facts the achievements need.
///
/// `isFirstRace` is passed in by the caller because the save has no race count:
/// `AppModel` reads the profile's star total before recording the result.
struct RaceEvents: Equatable, Sendable {
    let balloons: Int
    let track: TrackID
    let car: CarID
    let stars: Int
    let trophy: Bool
    let isFirstRace: Bool

    var achievements: [AchievementID] {
        var ids: [AchievementID] = []
        if isFirstRace { ids.append(.firstRace) }
        if balloons >= AchievementCatalog.balloonsForEight { ids.append(.eightBalloons) }
        if stars >= 3 { ids.append(.threeStars) }
        if track == .snowTown { ids.append(.snowDay) }
        if track == .snowTown, stars >= 3 { ids.append(.snowPerfect) }
        if track == .snowTown, car == .polarBear { ids.append(.snowplowRider) }
        if trophy { ids.append(.trophy) }
        return ids
    }
}
