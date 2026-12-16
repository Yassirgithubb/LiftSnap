import Foundation

/// The research behind the coaching rules. Tags match `CoachReason.sources`.
struct EvidenceSource: Identifiable {
    var tag: String
    var citation: String
    var size: String
    var finding: String
    var url: String?
    var id: String { tag }

    static let all: [EvidenceSource] = [
        EvidenceSource(
            tag: "ACSM 2026",
            citation: "Phillips SM et al. ACSM Position Stand. Resistance Training Prescription for Muscle Function, Hypertrophy, and Physical Performance in Healthy Adults: An Overview of Reviews. Med Sci Sports Exerc, 2026.",
            size: "137 systematic reviews, more than 30,000 participants",
            finding: "Strength: at least 80 % of 1RM, 2–3 sets, at least 2 sessions a week. Hypertrophy: at least 10 sets per muscle per week, any load from about 30 % to 100 % of 1RM if sets end near failure (about 2–3 reps in reserve). Power: 30–70 % of 1RM.",
            url: "https://acsm.org/science-spotlight-acsm-releases-new-position-stand-on-resistance-training/"),
        EvidenceSource(
            tag: "Pelland 2024",
            citation: "Pelland JC, Remmert JF, Robinson ZP, Hinson SR, Zourdos MC. The Resistance Training Dose-Response: Meta-Regressions Exploring the Effects of Weekly Volume and Frequency on Muscle Hypertrophy and Strength Gain. SportRxiv, 2024.",
            size: "67 studies, 2,058 participants",
            finding: "More weekly sets give more muscle and more strength, with diminishing returns (much sharper for strength). Training a muscle more often adds strength but has little effect on size when sets are equal.",
            url: "https://sportrxiv.org/index.php/server/preprint/view/460"),
        EvidenceSource(
            tag: "Remmert 2025",
            citation: "Remmert JF, Pelland JC, Robinson ZP, Hinson SR, Zourdos MC. Is There Too Much of a Good Thing? Meta-Regressions of the Effect of Per-Session Volume on Hypertrophy and Strength. SportRxiv, 2025.",
            size: "Meta-regression of the same trial database",
            finding: "Gains per session level off: beyond about 11 sets per muscle (hypertrophy) or about 2 direct sets (strength), extra benefit was too small to detect.",
            url: "https://sportrxiv.org/index.php/server/preprint/view/537"),
        EvidenceSource(
            tag: "Schoenfeld 2017",
            citation: "Schoenfeld BJ, Ogborn D, Krieger JW. Dose-response relationship between weekly resistance training volume and increases in muscle mass. J Sports Sci, 2017.",
            size: "15 studies",
            finding: "10 or more sets per muscle per week produced more growth than fewer than 5.",
            url: nil),
        EvidenceSource(
            tag: "Lopez 2021",
            citation: "Lopez P et al. Resistance Training Load Effects on Muscle Hypertrophy and Strength Gain: Systematic Review and Network Meta-analysis. Med Sci Sports Exerc, 2021.",
            size: "28 studies, 747 adults",
            finding: "Muscle growth was similar with low (<60 %), moderate and high (≥80 %) loads taken to failure. Strength gains favoured high loads (high vs low SMD 0.60).",
            url: "https://pubmed.ncbi.nlm.nih.gov/33433148/"),
        EvidenceSource(
            tag: "Robinson 2024",
            citation: "Robinson ZP et al. Exploring the Dose-Response Relationship Between Estimated Resistance Training Proximity to Failure, Strength Gain, and Muscle Hypertrophy: A Series of Meta-Regressions. Sports Med, 2024.",
            size: "55 studies",
            finding: "Muscle growth increased as sets ended closer to failure. Strength gains showed no clear relationship with proximity to failure.",
            url: "https://sportrxiv.org/index.php/server/preprint/view/295"),
        EvidenceSource(
            tag: "Refalo 2023",
            citation: "Refalo MC, Helms ER, Trexler ET, Hamilton DL, Fyfe JJ. Influence of Resistance Training Proximity-to-Failure on Skeletal Muscle Hypertrophy. Sports Med, 2023.",
            size: "15 studies",
            finding: "Training all the way to failure gave at most a trivial extra growth effect (ES 0.19) compared with stopping short.",
            url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC9935748/"),
        EvidenceSource(
            tag: "Nuzzo 2024",
            citation: "Nuzzo JL et al. Maximal Number of Repetitions at Percentages of the One Repetition Maximum: A Meta-Regression and Moderator Analysis of Sex, Age, Training Status, and Exercise. Sports Med, 2024.",
            size: "269 studies, 7,289 people",
            finding: "About 5 reps to failure at 90 % of 1RM and about 15 at 70 %. Sex, age and training status made little difference; leg press allowed more reps than bench press.",
            url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC10933212/"),
        EvidenceSource(
            tag: "Halperin 2022",
            citation: "Halperin I et al. Accuracy in Predicting Repetitions to Task Failure in Resistance Exercise: A Scoping Review and Exploratory Meta-analysis. Sports Med, 2022.",
            size: "12 studies, 414 participants",
            finding: "People underestimate how many reps they have left by about 1 rep on average, a bit more accurately near failure.",
            url: "https://sportrxiv.org/index.php/server/preprint/view/67"),
        EvidenceSource(
            tag: "Hickmott 2022",
            citation: "Hickmott LM, Chilibeck PD, Shaw KA, Butcher SJ. The Effect of Load and Volume Autoregulation on Muscular Strength and Hypertrophy. Sports Med Open, 2022.",
            size: "6 trials, 133 participants (load autoregulation)",
            finding: "Adjusting load by reps in reserve / RPE gave strength gains similar to, or slightly better than, fixed percentages (SMD 0.30, not significant).",
            url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC8762534/"),
        EvidenceSource(
            tag: "Plotkin 2022",
            citation: "Plotkin D et al. Progressive overload without progressing load? The effects of load or repetition progression on muscular adaptations. PeerJ, 2022.",
            size: "1 randomized trial, 43 trained adults",
            finding: "Adding reps at the same weight grew muscle as well as adding weight; adding weight was slightly better for 1RM.",
            url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC9528903/"),
        EvidenceSource(
            tag: "Singer 2024",
            citation: "Singer A et al. Give it a rest: a systematic review with Bayesian meta-analysis on the effect of inter-set rest interval duration on muscle hypertrophy. Front Sports Act Living, 2024.",
            size: "9 studies",
            finding: "Rest longer than 60 s gave a small growth advantage; beyond 90 s there was no appreciable extra benefit.",
            url: "https://www.frontiersin.org/articles/10.3389/fspor.2024.1429789/full"),
        EvidenceSource(
            tag: "Grgic 2018",
            citation: "Grgic J et al. Effects of Rest Interval Duration in Resistance Training on Measures of Muscular Strength: A Systematic Review. Sports Med, 2018.",
            size: "Systematic review of randomized trials",
            finding: "In trained lifters, rest of 2 minutes or more tended to give better strength gains than short rest.",
            url: "https://vuir.vu.edu.au/38537/"),
        EvidenceSource(
            tag: "Men 2026",
            citation: "Men M et al. Rest interval duration and strength gains: systematic review and meta-analysis. Front Physiol, 2026.",
            size: "21 randomized studies",
            finding: "Longer rest modestly favoured 1RM gains, but estimates were compatible with no difference; certainty low.",
            url: "https://news-medical.net/news/20261209/Does-resting-longer-between-sets-really-make-you-stronger.aspx"),
        EvidenceSource(
            tag: "Schoenfeld 2021",
            citation: "Schoenfeld BJ, Grgic J, Van Every DW, Plotkin DL. Loading Recommendations for Muscle Strength, Hypertrophy, and Local Endurance: A Re-Examination of the Repetition Continuum. Sports (Basel), 2021.",
            size: "Narrative review of trials",
            finding: "Any advantage of light loads for muscular endurance is uncertain and seems limited to very high rep ranges.",
            url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7927075/"),
        EvidenceSource(
            tag: "ACSM 2009",
            citation: "Ratamess NA et al. ACSM Position Stand. Progression Models in Resistance Training for Healthy Adults. Med Sci Sports Exerc, 2009.",
            size: "Expert consensus",
            finding: "Short rest (about 1 minute or less) for muscular endurance; load increases of about 2–10 % when the target reps are exceeded.",
            url: nil),
    ]

    static func find(_ tag: String) -> EvidenceSource? { all.first { $0.tag == tag } }
}
