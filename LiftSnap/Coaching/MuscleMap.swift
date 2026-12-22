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
/// 1 = the muscle is a main target. 0.5 = trials measured real growth there, but less than
/// from direct work. A muscle that is only "involved" (it works, but trials found little or
/// no growth) gets nothing. Fractional counting with indirect sets at about half fit the
/// hypertrophy data best (Pelland 2024).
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
            MovementCredit(credits: [.midChest: 1, .lowerChest: 1, .upperChest: 0.5, .frontDelts: 0.5, .tricepsOuter: 0.5],
                           note: "Flat pressing grows the middle and lower chest most. It also grew the outer triceps heads, but barely the long head.",
                           sources: ["Brandão 2020", "Cabral 2022"])
        case .inclinePress:
            MovementCredit(credits: [.upperChest: 1, .midChest: 0.5, .frontDelts: 0.5, .tricepsOuter: 0.5],
                           note: "An incline shifts the work to the upper (clavicular) chest and front delts.",
                           sources: ["Cabral 2022", "Brandão 2020"])
        case .declinePress:
            MovementCredit(credits: [.lowerChest: 1, .midChest: 0.5, .frontDelts: 0.5, .tricepsOuter: 0.5],
                           note: "Decline pressing and dips favour the lower chest; the outer triceps heads help.",
                           sources: ["Cabral 2022", "Brandão 2020"])
        case .chestFly:
            MovementCredit(credits: [.midChest: 1, .lowerChest: 0.5, .upperChest: 0.5],
                           note: "Flyes isolate the chest; the arms stay straight, so triceps get nothing.",
                           sources: ["Cabral 2022"])
        case .shoulderPress:
            MovementCredit(credits: [.frontDelts: 1, .sideDelts: 0.5, .tricepsOuter: 0.5],
                           note: "Overhead pressing mostly trains the front delts, with real help from the side delts and outer triceps.",
                           sources: ["Brandão 2020"])
        case .lateralRaise:
            MovementCredit(credits: [.sideDelts: 1],
                           note: "Lateral raises isolate the side delts.", sources: [])
        case .rearDeltFly:
            MovementCredit(credits: [.rearDelts: 1, .midBack: 0.5],
                           note: "Rear delt work, with help from the mid back.", sources: [])
        case .shrug:
            MovementCredit(credits: [.upperTraps: 1], note: "Shrugs isolate the upper traps.", sources: [])
        case .pulldown:
            MovementCredit(credits: [.lats: 1, .midBack: 0.5, .biceps: 0.5],
                           note: "Pulldowns train the lats. In a 10-week trial they grew the biceps about as much as curls did, so biceps get half a set.",
                           sources: ["Gentil 2015"])
        case .row:
            MovementCredit(credits: [.midBack: 1, .lats: 1, .rearDelts: 0.5, .biceps: 0.5],
                           note: "Rows train the mid back and lats, with real help from the rear delts and biceps.",
                           sources: ["Gentil 2015"])
        case .pullover:
            MovementCredit(credits: [.lats: 1], note: "Straight-arm work isolates the lats.", sources: [])
        case .bicepsCurl:
            MovementCredit(credits: [.biceps: 1, .forearms: 0.5],
                           note: "Curls train the biceps, with help from the forearm flexors.", sources: ["Gentil 2015"])
        case .hammerCurl:
            MovementCredit(credits: [.biceps: 1, .forearms: 1],
                           note: "A neutral grip shifts work to the brachioradialis in the forearm.", sources: [])
        case .tricepsPushdown:
            MovementCredit(credits: [.tricepsOuter: 1, .tricepsLong: 1],
                           note: "Pushdowns grew all three triceps heads in trials, overhead work a little more.",
                           sources: ["Maeo 2023"])
        case .overheadTricepsExtension:
            MovementCredit(credits: [.tricepsLong: 1, .tricepsOuter: 1],
                           note: "Overhead extensions grew the long head about 40 % more than pushdowns.",
                           sources: ["Maeo 2023"])
        case .squat:
            MovementCredit(credits: [.quads: 1, .glutes: 1, .adductors: 1],
                           note: "Deep squats grew the quads, glutes and inner thighs. They didn't grow the hamstrings or the rectus femoris.",
                           sources: ["Kubo 2019", "Plotkin 2023"])
        case .legPress:
            MovementCredit(credits: [.quads: 1, .glutes: 0.5, .adductors: 0.5],
                           note: "Leg presses train the quads; glutes and inner thighs help, hamstrings don't grow.",
                           sources: ["Kubo 2019"])
        case .lunge:
            MovementCredit(credits: [.quads: 1, .glutes: 1, .adductors: 0.5],
                           note: "Lunges and split squats train the quads and glutes.", sources: ["Kubo 2019"])
        case .legExtension:
            MovementCredit(credits: [.quads: 1, .rectusFemoris: 1],
                           note: "Leg extensions are the best way to grow the rectus femoris, which squats miss.",
                           sources: ["Kubo 2019"])
        case .legCurl:
            MovementCredit(credits: [.hamstrings: 1],
                           note: "Leg curls isolate the hamstrings; seated curls grew them more than lying curls.",
                           sources: ["Maeo 2021"])
        case .hipHinge:
            MovementCredit(credits: [.hamstrings: 1, .glutes: 1, .lowerBack: 0.5, .adductors: 0.5],
                           note: "Hinges train the hamstrings and glutes, with help from the lower back.", sources: [])
        case .hipThrust:
            MovementCredit(credits: [.glutes: 1],
                           note: "Hip thrusts grew the glutes as much as squats, but not the quads or inner thighs.",
                           sources: ["Plotkin 2023"])
        case .backExtension:
            MovementCredit(credits: [.lowerBack: 1, .glutes: 0.5, .hamstrings: 0.5],
                           note: "Back extensions train the lower back, glutes and hamstrings.", sources: [])
        case .hipAbduction:
            MovementCredit(credits: [.hipAbductors: 1], note: "Abduction trains the side glutes.", sources: [])
        case .hipAdduction:
            MovementCredit(credits: [.adductors: 1], note: "Adduction trains the inner thighs.", sources: [])
        case .calfRaise:
            MovementCredit(credits: [.calves: 1], note: "Calf raises isolate the calves.", sources: [])
        case .crunch:
            MovementCredit(credits: [.abs: 1], note: "Crunches train the abs.", sources: [])
        case .obliqueTwist:
            MovementCredit(credits: [.obliques: 1, .abs: 0.5], note: "Rotation and side bends train the obliques.", sources: [])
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
