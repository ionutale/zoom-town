#if DEBUG
import Foundation

/// The DEBUG-only launch surface for the UI suite and the App Store
/// screenshot script. It is compiled out of Release, so no demo argument can
/// reach a shipped app.
///
/// The hooks only seed a save, choose a route and (for a race screenshot)
/// complete the existing race through `RaceSession.finishForDemo`. They never
/// fake a product screen or a price: results and the trophy still come from
/// the real finish and recording path.
struct DemoLaunch {
    /// One seeded child. Idempotent: an occupied slot keeps the saved child.
    struct Seed {
        var stars: Int
        var trophySeen: Bool
        var track: TrackID
        var car: CarID
    }

    /// The Full unlock for this session, without touching StoreKit or the
    /// persisted entitlement cache.
    var fullUnlock = false

    var lang: Lang?
    var route: AppRoute?
    var seed: Seed?
    var seedAllProfiles = false
    var race: (track: TrackID, car: CarID)?
    var finishBalloons: Int?
    /// UI-test seed: boost charges granted at race start, like the balloons a
    /// real race would have collected. DEBUG only.
    var boostCharges: Int?

    /// Whether this launch owns the initial screen. A language-only override
    /// must leave the existing `-race-demo` route intact.
    var usesDemoRoute: Bool {
        route != nil || race != nil || seed != nil || seedAllProfiles
    }

    init?(arguments: [String]) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag),
                  index + 1 < arguments.count
            else { return nil }
            return arguments[index + 1]
        }

        if arguments.contains("-unlock-demo") {
            fullUnlock = true
        }

        if let raw = value(after: "-demo-lang") {
            lang = Lang(rawValue: raw)
        }

        if let raw = value(after: "-demo-boost"), let count = Int(raw) {
            boostCharges = min(CarTuning.maxCharges, max(0, count))
        }

        if let raw = value(after: "-demo-seed-profile") {
            let stars = min(3, max(0, Int(raw) ?? 0))
            seed = Seed(
                stars: stars,
                trophySeen: false,
                track: .sunnyTown,
                car: .bear
            )
        }

        if arguments.contains("-demo-profiles") {
            seedAllProfiles = true
            route = .profiles
        }

        if arguments.contains("-demo-settings") {
            seedAllProfiles = true
            route = .settings
        }

        // The paid screenshot surfaces: Snow Town with the polar bear.
        let paidSeed = Seed(
            stars: 3,
            trophySeen: true,
            track: .snowTown,
            car: .polarBear
        )

        if arguments.contains("-demo-garage") {
            fullUnlock = true
            seed = paidSeed
            route = .garage
        }

        if arguments.contains("-demo-race") {
            fullUnlock = true
            seed = paidSeed
            route = .race
            race = (.snowTown, .polarBear)
        }

        if arguments.contains("-demo-results") {
            fullUnlock = true
            seed = paidSeed
            route = .race
            race = (.snowTown, .polarBear)
            finishBalloons = StarRules.totalBalloons
        }

        if arguments.contains("-demo-trophy") {
            // Two saved stars: the deterministic 15-balloon finish below is
            // the race that first reaches three and earns the trophy.
            fullUnlock = true
            seed = Seed(
                stars: 2,
                trophySeen: false,
                track: .snowTown,
                car: .polarBear
            )
            route = .race
            race = (.snowTown, .polarBear)
            finishBalloons = StarRules.totalBalloons
        }

        if arguments.contains("-demo-preview") {
            // App Preview recording: the garage opens with Snow Town and the
            // polar bear selected, two saved stars and the trophy still
            // unseen, so the scripted race ends on the three-star trophy.
            fullUnlock = true
            seed = Seed(
                stars: 2,
                trophySeen: false,
                track: .snowTown,
                car: .polarBear
            )
            route = .garage
        }

        if route == nil, seed == nil, !seedAllProfiles, !fullUnlock, lang == nil,
           boostCharges == nil {
            return nil
        }
    }

    /// Applies the language and seeded children. Occupied slots are never
    /// overwritten, so a second launch preserves the child's real progress.
    func apply(to save: SaveData, now: Date = Date()) -> SaveData {
        var updated = save
        if let lang {
            updated.settings.lang = lang
        }

        if seedAllProfiles {
            updated = fillSlot(
                updated,
                slot: 0,
                profile: makeProfile(
                    avatar: .star,
                    stars: 3,
                    trophySeen: true,
                    track: .snowTown,
                    car: .polarBear,
                    now: now
                )
            )
            updated = fillSlot(
                updated,
                slot: 1,
                profile: makeProfile(
                    avatar: .flower,
                    stars: 2,
                    trophySeen: true,
                    track: .candyHills,
                    car: .fox,
                    now: now
                )
            )
            updated = fillSlot(
                updated,
                slot: 2,
                profile: makeProfile(
                    avatar: .moon,
                    stars: 1,
                    trophySeen: true,
                    track: .harborDash,
                    car: .cat,
                    now: now
                )
            )
        }

        if let seed {
            updated = fillSlot(
                updated,
                slot: 0,
                profile: makeProfile(
                    avatar: .star,
                    stars: seed.stars,
                    trophySeen: seed.trophySeen,
                    track: seed.track,
                    car: seed.car,
                    now: now
                )
            )
        }

        return updated
    }

    private func fillSlot(
        _ save: SaveData,
        slot: Int,
        profile: Profile
    ) -> SaveData {
        guard save.profiles.indices.contains(slot),
              save.profiles[slot] == nil
        else { return save }
        var updated = save
        updated.profiles[slot] = profile
        return updated
    }

    private func makeProfile(
        avatar: AvatarID,
        stars: Int,
        trophySeen: Bool,
        track: TrackID,
        car: CarID,
        now: Date
    ) -> Profile {
        let entitlement: Entitlement = fullUnlock ? .full : .free
        return Profile(
            avatar: avatar,
            bestStars: min(3, max(0, stars)),
            selectedCar: canSelect(car: car, entitlement: entitlement) ? car : .bear,
            selectedTrack: canSelect(track: track, entitlement: entitlement)
                ? track
                : .sunnyTown,
            tutorialSeen: true,
            trophySeen: trophySeen,
            updatedAt: now
        )
    }
}
#endif
