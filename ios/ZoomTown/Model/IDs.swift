enum AvatarID: String, Codable, CaseIterable, Sendable {
    case star
    case flower
    case moon
}

enum Lang: String, Codable, Sendable {
    case it
    case en
}

enum CarID: String, Codable, CaseIterable, Sendable {
    case bear
    case bunny
    case fox
    case cat
    case polarBear
}

enum TrackID: String, Codable, CaseIterable, Sendable {
    case sunnyTown
    case parkLoop
    case harborDash
    case dinoValley
    case candyHills
    case snowTown
}
