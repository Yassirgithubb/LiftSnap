import Foundation

/// The muscle parts the body shows and counts. Each belongs to one `MuscleGroup`.
enum MuscleRegion: String, CaseIterable, Codable, Identifiable {
    case upperChest, midChest, lowerChest
    case frontDelts, sideDelts, rearDelts
    case biceps, forearms, tricepsLong, tricepsOuter
    case upperTraps, lats, midBack, lowerBack
    case abs, obliques
    case glutes, hipAbductors
    case quads, rectusFemoris, adductors, hamstrings, calves

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .upperChest: "Upper chest"
        case .midChest: "Mid chest"
        case .lowerChest: "Lower chest"
        case .frontDelts: "Front delts"
        case .sideDelts: "Side delts"
        case .rearDelts: "Rear delts"
        case .biceps: "Biceps"
        case .forearms: "Forearms"
        case .tricepsLong: "Triceps long head"
        case .tricepsOuter: "Triceps outer heads"
        case .upperTraps: "Upper traps"
        case .lats: "Lats"
        case .midBack: "Mid back"
        case .lowerBack: "Lower back"
        case .abs: "Abs"
        case .obliques: "Obliques"
        case .glutes: "Glutes"
        case .hipAbductors: "Side glutes"
        case .quads: "Quads"
        case .rectusFemoris: "Front of thigh (rectus femoris)"
        case .adductors: "Inner thigh (adductors)"
        case .hamstrings: "Hamstrings"
        case .calves: "Calves"
        }
    }

    var group: MuscleGroup {
        switch self {
        case .upperChest, .midChest, .lowerChest: .chest
        case .frontDelts, .sideDelts, .rearDelts: .shoulders
        case .biceps, .forearms: .biceps
        case .tricepsLong, .tricepsOuter: .triceps
        case .upperTraps, .lats, .midBack, .lowerBack: .back
        case .abs, .obliques: .core
        case .glutes, .hipAbductors: .glutes
        case .quads, .rectusFemoris, .adductors, .hamstrings, .calves: .legs
        }
    }

    static func of(_ group: MuscleGroup) -> [MuscleRegion] { allCases.filter { $0.group == group } }
}

/// How much one set of a movement counts for each muscle part.
///
/// A main target counts 1 set. A helper muscle counts only what a training study measured:
/// its growth from this movement divided by its growth from direct work in the same study
/// (for example bench press grew total triceps 4.8 % vs 9.5 % from triceps extensions, so 0.51).
/// Where no study measured growth in a helper muscle, it counts 0, however much it "works".
struct MovementCredit {
    var credits: [MuscleRegion: Double]
    /// One plain sentence on what the research found, with its sources.
    var note: String
    var sources: [String]
}

enum MovementPattern: String, CaseIterable, Codable, Identifiable {
    case flatPress, inclinePress, declinePress, chestFly
    case shoulderPress, lateralRaise, rearDeltFly, shrug
    case pulldown, row, pullover
    case bicepsCurl, hammerCurl, tricepsPushdown, overheadTricepsExtension
    case squat, legPress, lunge, legExtension, legCurl, hipHinge, hipThrust, backExtension
    case hipAbduction, hipAdduction, calfRaise
    case crunch, obliqueTwist

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .flatPress: "Chest press / flat bench"
        case .inclinePress: "Incline press"
        case .declinePress: "Decline press / dips"
        case .chestFly: "Chest fly / pec deck"
        case .shoulderPress: "Shoulder press"
        case .lateralRaise: "Lateral raise"
        case .rearDeltFly: "Rear delt fly / face pull"
        case .shrug: "Shrug"
        case .pulldown: "Lat pulldown / pull-up"
        case .row: "Row"
        case .pullover: "Pullover / straight-arm pulldown"
        case .bicepsCurl: "Biceps curl"
        case .hammerCurl: "Hammer curl"
        case .tricepsPushdown: "Triceps pushdown / extension"
        case .overheadTricepsExtension: "Overhead triceps extension"
        case .squat: "Squat / hack squat"
        case .legPress: "Leg press"
        case .lunge: "Lunge / split squat"
        case .legExtension: "Leg extension"
        case .legCurl: "Leg curl"
        case .hipHinge: "Deadlift / Romanian deadlift"
        case .hipThrust: "Hip thrust / glute bridge"
        case .backExtension: "Back extension"
        case .hipAbduction: "Hip abduction"
        case .hipAdduction: "Hip adduction"
        case .calfRaise: "Calf raise"
        case .crunch: "Crunch / ab machine"
        case .obliqueTwist: "Rotary torso / side bend"
        }
    }

    /// The main muscle group, used for the coach's per-muscle counts and the exercise icon.
    var group: MuscleGroup {
        switch self {
        case .flatPress, .inclinePress, .declinePress, .chestFly: .chest
        case .shoulderPress, .lateralRaise, .rearDeltFly: .shoulders
        case .shrug, .pulldown, .row, .pullover, .backExtension: .back
        case .bicepsCurl, .hammerCurl: .biceps
        case .tricepsPushdown, .overheadTricepsExtension: .triceps
        case .squat, .legPress, .lunge, .legExtension, .legCurl, .hipHinge, .hipAdduction, .calfRaise: .legs
        case .hipThrust, .hipAbduction: .glutes
        case .crunch, .obliqueTwist: .core
        }
    }

    var credit: MovementCredit {
        switch self {
        case .flatPress:
            MovementCredit(credits: [.midChest: 1, .lowerChest: 1, .upperChest: 0.51, .tricepsOuter: 0.51],
                           note: "Flat bench grew the upper chest about half as much as incline bench did (32 % vs 62 %), and the triceps about half as much as triceps extensions (4.8 % vs 9.5 %, almost all in the outer heads). No study has measured front delt growth from pressing, so it counts 0.",
                           sources: ["Chaves 2020", "Brandão 2020"])
        case .inclinePress:
            MovementCredit(credits: [.upperChest: 1, .midChest: 1, .lowerChest: 1, .tricepsOuter: 0.51],
                           note: "Incline bench grew the upper chest twice as much as flat bench, and the middle and lower chest at least as much. Triceps credit comes from the bench press trial (same pressing motion).",
                           sources: ["Chaves 2020", "Brandão 2020"])
        case .declinePress:
            MovementCredit(credits: [.lowerChest: 1, .midChest: 1, .tricepsOuter: 0.51],
                           note: "Decline pressing and dips target the lower and middle chest. Triceps credit comes from the bench press trial; no study measured upper chest or delt growth here.",
                           sources: ["Brandão 2020"])
        case .chestFly:
            MovementCredit(credits: [.upperChest: 1, .midChest: 1, .lowerChest: 1],
                           note: "The pec deck grew the upper and lower chest equally (about 17–21 %). Arms stay straight, so triceps get nothing.",
                           sources: ["Pinto 2025"])
        case .shoulderPress:
            MovementCredit(credits: [.frontDelts: 1],
                           note: "Shoulder presses target the front delts. No study has measured side delt or triceps growth from them, so those count 0.",
                           sources: [])
        case .lateralRaise:
            MovementCredit(credits: [.sideDelts: 1], note: "Lateral raises isolate the side delts.", sources: [])
        case .rearDeltFly:
            MovementCredit(credits: [.rearDelts: 1], note: "Rear delt work. Mid back growth hasn't been measured, so it counts 0.", sources: [])
        case .shrug:
            MovementCredit(credits: [.upperTraps: 1], note: "Shrugs isolate the upper traps.", sources: [])
        case .pulldown:
            MovementCredit(credits: [.lats: 1, .biceps: 1],
                           note: "Lat pulldowns alone grew the biceps as much as curls alone (6.1 % vs 5.8 %, untrained men), so biceps count fully. Mid back growth hasn't been measured.",
                           sources: ["Gentil 2015"])
        case .row:
            MovementCredit(credits: [.midBack: 1, .lats: 1],
                           note: "Rows target the mid back and lats. No study has measured biceps or rear delt growth from rows, so those count 0.",
                           sources: [])
        case .pullover:
            MovementCredit(credits: [.lats: 1], note: "Straight-arm work isolates the lats.", sources: [])
        case .bicepsCurl:
            MovementCredit(credits: [.biceps: 1], note: "Curls target the biceps. Forearm growth hasn't been measured, so it counts 0.", sources: [])
        case .hammerCurl:
            MovementCredit(credits: [.biceps: 1, .forearms: 1],
                           note: "A neutral grip targets the brachioradialis (forearm) as well as the biceps.", sources: [])
        case .tricepsPushdown:
            MovementCredit(credits: [.tricepsOuter: 1, .tricepsLong: 1],
                           note: "Pushdowns grew all three triceps heads; overhead work grew them a little more.",
                           sources: ["Maeo 2023"])
        case .overheadTricepsExtension:
            MovementCredit(credits: [.tricepsLong: 1, .tricepsOuter: 1],
                           note: "Overhead and lying extensions grew the long head most (+17.5 % to +28.5 %).",
                           sources: ["Maeo 2023", "Brandão 2020"])
        case .squat:
            MovementCredit(credits: [.quads: 1, .glutes: 1, .adductors: 1],
                           note: "Deep squats grew the glutes (6.7 %) and inner thighs (6.2 %) as much as the quads (4.9 %), but not the hamstrings or the rectus femoris, which count 0.",
                           sources: ["Kubo 2019", "Plotkin 2023"])
        case .legPress:
            MovementCredit(credits: [.quads: 1],
                           note: "Leg presses target the quads. Glute and inner-thigh growth hasn't been measured for them, so those count 0.",
                           sources: [])
        case .lunge:
            MovementCredit(credits: [.quads: 1, .glutes: 1],
                           note: "Lunges and split squats target the quads and glutes.", sources: [])
        case .legExtension:
            MovementCredit(credits: [.quads: 1, .rectusFemoris: 1],
                           note: "Leg extensions grow the rectus femoris, which squats miss.",
                           sources: ["Kubo 2019"])
        case .legCurl:
            MovementCredit(credits: [.hamstrings: 1],
                           note: "Leg curls isolate the hamstrings; seated curls grew them more than lying curls.",
                           sources: ["Maeo 2021"])
        case .hipHinge:
            MovementCredit(credits: [.hamstrings: 1, .glutes: 1],
                           note: "Hinges target the hamstrings and glutes. Lower back growth hasn't been measured, so it counts 0.", sources: [])
        case .hipThrust:
            MovementCredit(credits: [.glutes: 1],
                           note: "Hip thrusts grew the glutes as much as squats, but the quads and inner thighs clearly less, so those count 0.",
                           sources: ["Plotkin 2023"])
        case .backExtension:
            MovementCredit(credits: [.lowerBack: 1], note: "Back extensions target the lower back.", sources: [])
        case .hipAbduction:
            MovementCredit(credits: [.hipAbductors: 1], note: "Abduction trains the side glutes.", sources: [])
        case .hipAdduction:
            MovementCredit(credits: [.adductors: 1], note: "Adduction trains the inner thighs.", sources: [])
        case .calfRaise:
            MovementCredit(credits: [.calves: 1], note: "Calf raises isolate the calves.", sources: [])
        case .crunch:
            MovementCredit(credits: [.abs: 1], note: "Crunches train the abs.", sources: [])
        case .obliqueTwist:
            MovementCredit(credits: [.obliques: 1], note: "Rotation and side bends train the obliques.", sources: [])
        }
    }

    /// Words that identify the movement in a machine or exercise name, checked in order.
    private static let keywords: [(MovementPattern, [String])] = [
        (.overheadTricepsExtension, ["overhead tricep", "overhead extension", "french press", "skull"]),
        (.tricepsPushdown, ["pushdown", "push down", "tricep"]),
        (.inclinePress, ["incline"]),
        (.declinePress, ["decline", "dip"]),
        (.chestFly, ["fly", "flye", "pec deck", "butterfly", "crossover"]),
        (.rearDeltFly, ["rear delt", "reverse fly", "reverse pec", "face pull"]),
        (.lateralRaise, ["lateral raise", "side raise", "lat raise", "deltoid raise"]),
        (.shoulderPress, ["shoulder press", "overhead press", "military", "arnold"]),
        (.shrug, ["shrug"]),
        (.pullover, ["pullover", "straight arm", "straight-arm"]),
        (.pulldown, ["pulldown", "pull down", "pull-up", "pull up", "pullup", " chin"]),
        (.row, ["row"]),
        (.hammerCurl, ["hammer"]),
        (.legCurl, ["leg curl", "hamstring curl", "lying curl", "seated curl", "nordic"]),
        (.bicepsCurl, ["curl", "bicep", "preacher"]),
        (.legExtension, ["leg extension", "quad extension"]),
        (.legPress, ["leg press"]),
        (.hipThrust, ["hip thrust", "glute bridge", "glute drive", "bridge"]),
        (.hipAbduction, ["abduct", "outer thigh"]),
        (.hipAdduction, ["adduct", "inner thigh"]),
        (.backExtension, ["back extension", "hyperextension", "lower back"]),
        (.hipHinge, ["deadlift", "rdl", "romanian", "good morning", "hinge"]),
        (.lunge, ["lunge", "split squat", "step up", "bulgarian"]),
        (.squat, ["squat", "pendulum", "belt squat"]),
        (.calfRaise, ["calf", "calves"]),
        (.obliqueTwist, ["rotary", "torso rotation", "twist", "oblique", "side bend"]),
        (.crunch, ["crunch", "ab ", "abs", "abdominal", "sit up", "sit-up"]),
        (.flatPress, ["chest press", "bench", "push up", "push-up", "pec press", "press"]),
    ]

    /// Best guess from a name like "Seated Leg Curl". nil when nothing matches.
    static func guess(name: String) -> MovementPattern? {
        let text = " " + name.lowercased() + " "
        for (pattern, words) in keywords where words.contains(where: { text.contains($0) }) {
            return pattern
        }
        return nil
    }
}

enum MuscleCredit {
    /// Credits for an exercise: from its movement, or 1 set for its main group if unknown.
    static func credits(pattern: MovementPattern?, group: MuscleGroup) -> [MuscleRegion: Double] {
        if let pattern { return pattern.credit.credits }
        return Dictionary(uniqueKeysWithValues: defaultRegions(group).map { ($0, 1.0) })
    }

    /// Where an exercise we can't classify lands on the body.
    static func defaultRegions(_ group: MuscleGroup) -> [MuscleRegion] {
        switch group {
        case .chest: [.midChest, .lowerChest]
        case .back: [.lats, .midBack]
        case .shoulders: [.frontDelts, .sideDelts]
        case .biceps: [.biceps]
        case .triceps: [.tricepsOuter, .tricepsLong]
        case .legs: [.quads]
        case .glutes: [.glutes]
        case .core: [.abs]
        case .other: []
        }
    }

    /// One set's credit for a whole group: the best-credited part of that group.
    static func groupCredit(_ credits: [MuscleRegion: Double], _ group: MuscleGroup) -> Double {
        MuscleRegion.of(group).map { credits[$0] ?? 0 }.max() ?? 0
    }
}
