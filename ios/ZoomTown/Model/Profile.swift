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
        avatar = try container.decode(AvatarID.self, forKey: .avatar)
        // Mirrors `readProfile` in the web save: an untrusted star count is
        // clamped to the 0...3 range instead of rejecting the whole save.
        let stored = try container.decodeIfPresent(Int.self, forKey: .bestStars) ?? 0
        bestStars = min(3, max(0, stored))
        selectedCar = try container.decode(CarID.self, forKey: .selectedCar)
        selectedTrack = try container.decode(TrackID.self, forKey: .selectedTrack)
        tutorialSeen = try container.decode(Bool.self, forKey: .tutorialSeen)
        trophySeen = try container.decode(Bool.self, forKey: .trophySeen)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }
}
