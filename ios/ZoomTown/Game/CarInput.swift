/// One frame of player intent.
///
/// `steer` is the assisted left/right control, in `-1...1`. `advancedDrag` is
/// the normalized Advanced drag offset, also `-1...1`; a non-nil value means
/// Advanced driving, and then it is the steering axis. The 6 px dead zone is
/// applied by `CarPhysics`, not by the input.
struct CarInput: Equatable, Sendable {
    var steer: Double
    var boost: Bool
    var advancedDrag: Double?

    init(steer: Double = 0, boost: Bool = false, advancedDrag: Double? = nil) {
        self.steer = steer
        self.boost = boost
        self.advancedDrag = advancedDrag
    }

    static let neutral = CarInput()
}
