import Foundation

/// Local persistence for the three-profile save.
protocol SaveStoring {
    func load() -> SaveData
    func save(_ data: SaveData)
}

/// Writes `Application Support/ZoomTown/save.v1.json` atomically.
///
/// A missing, unreadable or corrupt file loads as `SaveData.default`; the game
/// boots fresh rather than crashing or wiping progress in memory.
final class FileSaveStore: SaveStoring {
    /// Path below the Application Support directory.
    static let relativePath = "ZoomTown/save.v1.json"

    /// The save file. Exposed for tests and diagnostics.
    let fileURL: URL

    /// - Parameter directory: The Application Support base directory. Defaults
    ///   to the user-domain Application Support directory; tests pass a
    ///   temporary directory.
    init(directory: URL? = nil) {
        let base = directory
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        fileURL = base.appendingPathComponent(Self.relativePath)
    }

    func load() -> SaveData {
        guard let raw = try? Data(contentsOf: fileURL) else { return .default }
        return (try? SaveData.decode(from: raw)) ?? .default
    }

    func save(_ data: SaveData) {
        guard let encoded = try? data.encoded() else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            // The child keeps playing for this session when the disk is full.
        }
    }
}

/// Coerces an untrusted profile into the fields the current entitlement can
/// actually show. Stars are clamped, and a locked car or track falls back to
/// the always-free Bear and Sunny Town.
func normalize(_ profile: Profile, entitlement: Entitlement) -> Profile {
    var normalized = profile
    normalized.bestStars = min(3, max(0, normalized.bestStars))
    // The avatar is a non-failable enum, so an invalid value has already
    // fallen back to `.star` during decoding.
    if !availableCars(for: entitlement).contains(normalized.selectedCar) {
        normalized.selectedCar = .bear
    }
    if !availableTracks(for: entitlement).contains(normalized.selectedTrack) {
        normalized.selectedTrack = .sunnyTown
    }
    return normalized
}

/// Clears one profile slot, leaving the other two children's saves untouched.
func resetProfile(_ data: SaveData, slot: Int) -> SaveData {
    guard data.profiles.indices.contains(slot) else { return data }
    var copy = data
    copy.profiles[slot] = nil
    return copy
}

/// Outcome of recording a finished race.
struct RecordingResult: Equatable, Sendable {
    /// The save after the race. Unchanged when `recorded` is false.
    let save: SaveData
    /// Whether a trophy was newly earned by this race.
    let trophy: Bool
    /// Whether the requested slot held a profile and the race was written.
    let recorded: Bool
}

extension SaveData {
    /// Records a finished race into one profile slot.
    ///
    /// - Parameters:
    ///   - entitlement: The current unlock state. The trophy only counts while
    ///     the Full unlock is owned, so a free-tier three-star race leaves
    ///     `trophySeen` false for the trophy to appear after purchase.
    ///   - slot: The profile slot that raced. Both parameters are required:
    ///     omitting the slot could silently overwrite another child's profile.
    /// - Returns: The updated save, whether a trophy was newly earned, and
    ///   whether the slot actually held a profile.
    func recordingResult(
        stars: Int,
        car: CarID,
        at date: Date,
        entitlement: Entitlement,
        slot: Int
    ) -> RecordingResult {
        guard profiles.indices.contains(slot), var profile = profiles[slot] else {
            return RecordingResult(save: self, trophy: false, recorded: false)
        }

        let clampedStars = min(3, max(0, stars))
        profile.bestStars = min(3, max(0, max(profile.bestStars, clampedStars)))
        profile.selectedCar = car
        profile.tutorialSeen = true
        profile.updatedAt = date

        let earned = trophyEarned(bestStars: profile.bestStars, entitlement: entitlement)
        let trophy = earned && !profile.trophySeen
        if trophy {
            profile.trophySeen = true
        }

        var copy = self
        copy.profiles[slot] = profile
        return RecordingResult(save: copy, trophy: trophy, recorded: true)
    }
}
