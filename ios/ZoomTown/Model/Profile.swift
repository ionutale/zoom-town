import Foundation

struct Profile: Codable, Equatable, Sendable {
    var avatar: AvatarID
    var bestStars: Int
    var selectedCar: CarID
    var selectedTrack: TrackID
    var tutorialSeen: Bool
    var trophySeen: Bool
    var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case avatar
        case bestStars
        case selectedCar
        case selectedTrack
        case tutorialSeen
        case trophySeen
        case updatedAt
    }
}

extension Profile {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // A stored save is untrusted input. Every field falls back on its own
        // instead of rejecting the whole profile, mirroring `readProfile` in
        // the web save.
        avatar = (try? container.decode(AvatarID.self, forKey: .avatar)) ?? .star
        // An untrusted star count is clamped to the 0...3 range instead of
        // rejecting the whole save.
        let stored = try? container.decodeIfPresent(Int.self, forKey: .bestStars)
        bestStars = min(3, max(0, stored ?? 0))
        selectedCar = (try? container.decode(CarID.self, forKey: .selectedCar)) ?? .bear
        selectedTrack = (try? container.decode(TrackID.self, forKey: .selectedTrack)) ?? .sunnyTown
        tutorialSeen = (try? container.decode(Bool.self, forKey: .tutorialSeen)) ?? false
        trophySeen = (try? container.decode(Bool.self, forKey: .trophySeen)) ?? false
        updatedAt = (try? container.decode(Date.self, forKey: .updatedAt)) ?? .distantPast
    }
}
