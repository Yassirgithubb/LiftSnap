# The research behind LiftSnap's suggestions

Researched December 2026. LiftSnap only uses **systematic reviews, meta-analyses and position stands**
(studies that pool many trials and many people) to set its rules. Where the research leaves a gap,
the app says so and labels the advice **Limited evidence**.

## The headline findings

| Question | What the research shows | Evidence | Main sources |
|---|---|---|---|
| How many sets per muscle per week? | More sets mean more growth and strength, with smaller gains for each extra set. At least **10 sets per muscle per week** for muscle growth. | Strong | ACSM 2026, Schoenfeld 2017, Pelland 2024 |
| How many sets in one session? | Gains level off around **11 sets per muscle** (growth) and about **2 direct sets** (strength) per session. | Moderate (preprint) | Remmert 2025 |
| How often per week? | Train each muscle **at least twice a week**. Frequency adds strength; for size it matters little once weekly sets are equal. | Strong / moderate | ACSM 2026, Pelland 2024 |
| What load for muscle growth? | Anything from about **30 % to 100 % of your max** grows muscle similarly if sets end close to failure. | Strong | ACSM 2026, Lopez 2021 |
| What load for strength? | Heavy: **80 % of your max or more** (about 1–6 reps), 2–3 sets. | Strong | ACSM 2026, Lopez 2021 |
| How close to failure? | Growth improves as sets end closer to failure, but going all the way to failure adds little. About **1–3 reps in reserve** is the target. For strength, proximity to failure barely matters. | Strong | Robinson 2024, Refalo 2023, ACSM 2026 |
| How long to rest? | Muscle growth: **more than 60–90 s**; beyond 90 s no clear extra benefit. Strength: longer rest (2–3 min) may help a little, but trials are small. | Moderate / limited | Singer 2024, Grgic 2018, Men 2026 |
| Muscular endurance? | Lighter loads and higher reps (15+) to near failure. The advantage over moderate loads is uncertain. | Limited | Schoenfeld 2021, ACSM 2009 |
| How to progress? | Adding weight or adding reps both work for size; adding weight is slightly better for max strength. | Limited (one RCT) | Plotkin 2022 |
| Adjust by feel (reps in reserve)? | Adjusting load by reps in reserve is as good as fixed percentages, maybe slightly better. People misjudge their reps left by about 1 rep. | Moderate | Hickmott 2022, Halperin 2022 |
| How many reps at a given weight? | About **5 reps at 90 %** and **15 reps at 70 %** of your max; sex, age and training status make little difference. | Strong | Nuzzo 2024 |

## What the app does with it

### Your targets (chosen at setup, editable in Settings)

| Goal | Reps | Reps left (RIR) | Sets per exercise | Rest | Weekly sets per muscle |
|---|---|---|---|---|---|
| Build muscle | 6–15 | 1–3 (advanced: 0–2) | 3 (beginners: 2) | 1.5–2.5 min | 10+ |
| Get stronger | 3–6 | 1–3 | 3 (beginners: 2) | 2–3 min | not set |
| Muscular endurance | 15–25 | 1–3 | 3 (beginners: 2) | 45 s–1.5 min | not set |
| General fitness | 8–12 | 2–4 | 2 | 1–2 min | not set |

All goals: train each muscle at least twice a week (ACSM 2026).

Rep ranges are practical choices inside what the research supports: muscle grows across a wide
range of loads (ACSM 2026, Lopez 2021), so 6–15 reps keeps sets neither too heavy nor too long.

### After every set

1. **Next weight.** If the set landed in your rep range with the right reps left, keep the weight.
   Otherwise, the app estimates the weight that would land you in the middle of your range at your
   target effort, using the reps-to-load relationship from Nuzzo 2024 (5 reps at 90 %, 15 at 70 %,
   1 rep at 100 %, interpolated in between). Above 15 reps it assumes a flatter 1 % per rep; this
   part is an extrapolation and is labelled as limited evidence.
2. **Safety limits.** It never suggests more than +10 % or −15 % in one step (ACSM 2009 suggests
   2–10 % increases), and rounds to the machine's weight step (editable per exercise).
3. **Smaller than one step?** Then it keeps the weight and suggests 1–2 more reps instead
   (Plotkin 2022).
4. **Sets.** It counts your sets on the machine today and tells you when you've done your planned
   sets, with a starting weight for next time.
5. **Rest.** A countdown starts when you save the set.
6. **Volume.** For muscle growth it shows weekly sets for that muscle against the 10+ target, and
   warns when one session passes about 11 sets for one muscle.
7. **Why.** Every suggestion lists its reasons, the evidence level, and the sources.

### Next session

When you snap a machine you've used before, the review screen shows a plan from your last
session: go up if you reached the top of your rep range at your target effort, otherwise keep the
weight and add a rep (double progression, built on Plotkin 2022 and ACSM 2009).

### Which muscles a set counts for

Each movement credits muscle parts from training studies that measured growth (MRI or
ultrasound), not just muscle activity: 1 set where the part is a main target, ½ where trials
measured real but smaller growth, 0 where they found little or none. Counting indirect sets at
about half fit the hypertrophy data best (Pelland 2024).

- Squats grew the quads, adductors and glutes but not the hamstrings or the rectus femoris
  (Kubo 2019, Plotkin 2023), so those get 0. Leg extensions are what credit the rectus femoris.
- Hip thrusts grew the glutes as much as squats, but barely the quads or adductors (Plotkin 2023).
- Bench press grew the lateral triceps head but not the long head (Brandão 2020): outer heads ½,
  long head 0. Overhead extensions grew the long head about 1.4× more than pushdowns, and
  pushdowns still grew every head (Maeo 2023).
- Lat pulldowns grew the elbow flexors about as much as curls in untrained men (Gentil 2015):
  biceps ½.
- Incline vs flat pressing shifts work between the upper and lower chest (Cabral 2022, muscle
  activity only, so weaker evidence).
- Seated leg curls grew the hamstrings more than lying ones (Maeo 2021).
- Drop sets grew muscle as much as normal sets in about half to a third of the time
  (Sødal 2023, 6 studies, 142 people). A drop counts as part of the set before it, not as an
  extra set, which is the conservative reading.

## Honest limits

- Most trials last 6–16 weeks and use young, often untrained people. Long-term and
  advanced-lifter data are thinner.
- Several key analyses (Pelland 2024, Remmert 2025) were preprints when read. Their findings
  match the published ACSM 2026 overview.
- "Reps in reserve" is a self-estimate, off by about one rep on average (Halperin 2022). The app
  treats "5+" as 5, which can understate how easy a set was.
- Power training (fast lifts at 30–70 %) is in ACSM 2026 but not offered yet; it needs bar-speed
  measurement to coach well.
- This is training guidance for healthy adults, not medical advice.

## Sources

- **ACSM 2026**: Phillips SM et al. ACSM Position Stand. Resistance Training Prescription for
  Muscle Function, Hypertrophy, and Physical Performance in Healthy Adults: An Overview of Reviews.
  *Med Sci Sports Exerc*, 2026. 137 systematic reviews, more than 30,000 participants.
  [ACSM summary](https://acsm.org/science-spotlight-acsm-releases-new-position-stand-on-resistance-training/)
- **Pelland 2024**: Pelland JC et al. The Resistance Training Dose-Response: Meta-Regressions
  Exploring the Effects of Weekly Volume and Frequency on Muscle Hypertrophy and Strength Gain.
  SportRxiv. 67 studies, 2,058 participants.
  [Preprint](https://sportrxiv.org/index.php/server/preprint/view/460)
- **Remmert 2025**: Remmert JF et al. Is There Too Much of a Good Thing? Meta-Regressions of the
  Effect of Per-Session Volume on Hypertrophy and Strength. SportRxiv.
  [Preprint](https://sportrxiv.org/index.php/server/preprint/view/537)
- **Schoenfeld 2017**: Schoenfeld BJ, Ogborn D, Krieger JW. Dose-response relationship between
  weekly resistance training volume and increases in muscle mass. *J Sports Sci*, 2017. 15 studies.
- **Lopez 2021**: Lopez P et al. Resistance Training Load Effects on Muscle Hypertrophy and Strength
  Gain: Systematic Review and Network Meta-analysis. *Med Sci Sports Exerc*, 2021. 28 studies,
  747 adults. [PubMed](https://pubmed.ncbi.nlm.nih.gov/33433148/)
- **Robinson 2024**: Robinson ZP et al. Exploring the Dose-Response Relationship Between Estimated
  Resistance Training Proximity to Failure, Strength Gain, and Muscle Hypertrophy. *Sports Med*,
  2024. 55 studies. [Preprint](https://sportrxiv.org/index.php/server/preprint/view/295)
- **Refalo 2023**: Refalo MC et al. Influence of Resistance Training Proximity-to-Failure on Skeletal
  Muscle Hypertrophy. *Sports Med*, 2023. 15 studies.
  [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC9935748/)
- **Nuzzo 2024**: Nuzzo JL et al. Maximal Number of Repetitions at Percentages of the One Repetition
  Maximum. *Sports Med*, 2024. 269 studies, 7,289 people.
  [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC10933212/)
- **Halperin 2022**: Halperin I et al. Accuracy in Predicting Repetitions to Task Failure in
  Resistance Exercise. *Sports Med*, 2022. 12 studies, 414 participants.
  [Preprint](https://sportrxiv.org/index.php/server/preprint/view/67)
- **Hickmott 2022**: Hickmott LM et al. The Effect of Load and Volume Autoregulation on Muscular
  Strength and Hypertrophy. *Sports Med Open*, 2022.
  [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC8762534/)
- **Plotkin 2022**: Plotkin D et al. Progressive overload without progressing load? *PeerJ*, 2022.
  43 trained adults. [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC9528903/)
- **Singer 2024**: Singer A et al. Give it a rest: a systematic review with Bayesian meta-analysis on
  the effect of inter-set rest interval duration on muscle hypertrophy. *Front Sports Act Living*,
  2024. 9 studies. [Full text](https://www.frontiersin.org/articles/10.3389/fspor.2024.1429789/full)
- **Grgic 2018**: Grgic J et al. Effects of Rest Interval Duration in Resistance Training on
  Measures of Muscular Strength: A Systematic Review. *Sports Med*, 2018.
- **Men 2026**: Men M et al. Rest interval duration and strength: systematic review and
  meta-analysis. *Front Physiol*, 2026. 21 randomized studies.
  [Summary](https://news-medical.net/news/20261209/Does-resting-longer-between-sets-really-make-you-stronger.aspx)
- **Schoenfeld 2021**: Schoenfeld BJ et al. Loading Recommendations for Muscle Strength,
  Hypertrophy, and Local Endurance: A Re-Examination of the Repetition Continuum. *Sports*, 2021.
  [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC7927075/)
- **ACSM 2009**: Ratamess NA et al. ACSM Position Stand. Progression Models in Resistance Training
  for Healthy Adults. *Med Sci Sports Exerc*, 2009. Expert consensus.
