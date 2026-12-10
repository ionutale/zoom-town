import Foundation

struct SaveData: Codable, Equatable, Sendable {
    var version: Int
    var profiles: [Profile?]
    var settings: Settings

    init(
        version: Int = 1,
        profiles: [Profile?] = [nil, nil, nil],
        settings: Settings = .default
    ) {
        self.version = version
        self.profiles = profiles
        self.settings = settings
    }

    static let `default` = SaveData()

    func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    static func decode(from data: Data) throws -> SaveData {
        try JSONDecoder().decode(SaveData.self, from: data)
    }
}
