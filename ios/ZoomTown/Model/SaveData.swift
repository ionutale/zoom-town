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

    private enum CodingKeys: String, CodingKey {
        case version
        case profiles
        case settings
    }

    private static let slotCount = 3

    /// One saved slot. A slot is lossy on purpose: an invalid entry becomes an
    /// empty profile rather than taking the other two children's saves with it.
    private struct Slot: Decodable {
        let profile: Profile?

        init(from decoder: Decoder) throws {
            if (try? decoder.singleValueContainer().decodeNil()) == true {
                profile = nil
            } else {
                profile = try? Profile(from: decoder)
            }
        }
    }
}

extension SaveData {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // A save written by a newer build keeps every field we still
        // understand. Losing a child's stars is not an acceptable migration
        // cost, so the version is preserved rather than downgraded.
        version = max(1, (try? container.decodeIfPresent(Int.self, forKey: .version)) ?? 1)
        // `profiles` must be an array (or absent/null); anything else rejects
        // the whole save. Within the array, unknown or broken slots are padded
        // and extra slots are dropped so the app always has exactly three.
        let stored = try container.decodeIfPresent([Slot].self, forKey: .profiles)
        var slots = (stored ?? []).map(\.profile)
        if slots.count > Self.slotCount {
            slots = Array(slots.prefix(Self.slotCount))
        }
        while slots.count < Self.slotCount {
            slots.append(nil)
        }
        profiles = slots
        settings = (try? container.decode(Settings.self, forKey: .settings)) ?? .default
    }
}

extension SaveData {
    /// Returns a copy with `profile` in `slot`, or the unchanged save when the
    /// slot is outside the three-slot save.
    func withProfile(_ profile: Profile, at slot: Int) -> SaveData {
        guard profiles.indices.contains(slot) else { return self }
        var copy = self
        copy.profiles[slot] = profile
        return copy
    }
}
