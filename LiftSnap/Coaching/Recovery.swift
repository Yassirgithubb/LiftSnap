import Foundation

/// How long a muscle needs before it's ready again, so the body view can clear it.
///
/// After bench press and squats, performance came back within 24–48 h when sets stopped short
/// of failure, and later when they went to failure (Morán-Navarro 2017). A review of 24 studies
/// found lower-body and multi-joint work needs the longest recovery (J Hum Kinet 2024). So:
/// 48 h for upper-body muscles, 72 h for legs, glutes and lower back, plus 24 h if any set
/// that day went to failure (0 reps left).
enum MuscleRecovery {
    static func hours(for region: MuscleRegion, toFailure: Bool) -> Double {
        let base: Double
        switch region.group {
        case .legs, .glutes: base = 72
        case .back: base = region == .lowerBack ? 72 : 48
        default: base = 48
        }
        return base + (toFailure ? 24 : 0)
    }

    struct Status: Equatable {
        var lastTrained: Date
        var readyAt: Date
        func isRecovering(at now: Date) -> Bool { now < readyAt }
        /// 1 right after training, fading to 0 when ready.
        func remaining(at now: Date) -> Double {
            let total = readyAt.timeIntervalSince(lastTrained)
            guard total > 0 else { return 0 }
            return min(1, max(0, readyAt.timeIntervalSince(now) / total))
        }
    }

    /// `trainings`: when each set that credited this region happened, and whether it went to failure.
    static func status(for region: MuscleRegion, trainings: [(date: Date, toFailure: Bool)]) -> Status? {
        guard let last = trainings.max(by: { $0.date < $1.date }) else { return nil }
        let sameDay = trainings.filter { last.date.timeIntervalSince($0.date) < 12 * 3600 }
        let failure = sameDay.contains { $0.toFailure }
        return Status(lastTrained: last.date,
                      readyAt: last.date.addingTimeInterval(hours(for: region, toFailure: failure) * 3600))
    }
}
