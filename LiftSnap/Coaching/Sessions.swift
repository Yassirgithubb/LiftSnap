import Foundation

/// A gym session: sets logged close together in time.
struct TrainingSession<Item> {
    var start: Date
    var end: Date
    /// Oldest first.
    var items: [Item]

    var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// Splits sets into sessions.
///
/// A set continues the current session if it happens within 2 hours of the session's first
/// set (a normal gym session), or within 30 minutes of the previous set (so a long workout
/// isn't cut in two). Otherwise it starts a new session.
enum SessionGrouping {
    static let typicalDuration: TimeInterval = 2 * 3600
    static let maxGapInLongSession: TimeInterval = 30 * 60

    static func continues(sessionStart: Date, lastSet: Date, next: Date) -> Bool {
        let sinceStart = next.timeIntervalSince(sessionStart)
        let sinceLast = next.timeIntervalSince(lastSet)
        if sinceLast < 0 { return sinceStart >= 0 }
        return sinceStart <= typicalDuration || sinceLast <= maxGapInLongSession
    }

    /// Sessions, newest first. `date` gives each item's time.
    static func group<Item>(_ items: [Item], date: (Item) -> Date) -> [TrainingSession<Item>] {
        let sorted = items.sorted { date($0) < date($1) }
        var sessions: [TrainingSession<Item>] = []
        for item in sorted {
            let d = date(item)
            if var current = sessions.last, continues(sessionStart: current.start, lastSet: current.end, next: d) {
                current.items.append(item)
                current.end = d
                sessions[sessions.count - 1] = current
            } else {
                sessions.append(TrainingSession(start: d, end: d, items: [item]))
            }
        }
        return sessions.reversed()
    }

    /// The session a set taken at `now` would belong to, if one is still open.
    static func openSession<Item>(_ items: [Item], date: (Item) -> Date, now: Date = .now) -> TrainingSession<Item>? {
        guard let latest = group(items, date: date).first,
              continues(sessionStart: latest.start, lastSet: latest.end, next: now) else { return nil }
        return latest
    }
}
