enum StarRules {
    static let laps = 3
    static let balloonsPerLap = 5
    static let totalBalloons = laps * balloonsPerLap

    // The web compares against `TOTAL_BALLOONS / 2` in floating point, so eight
    // balloons (not seven) reach two stars. Round the half up to keep parity.
    static let twoStarBalloons = (totalBalloons + 1) / 2

    static func stars(forBalloons balloons: Int) -> Int {
        if balloons >= totalBalloons { return 3 }
        if balloons >= twoStarBalloons { return 2 }
        return 1
    }
}
