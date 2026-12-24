# LiftSnap

A gym set tracker for iPhone. After each set, take a photo of the machine: LiftSnap recognises the
machine, the muscle group it trains and the weight selected on the stack, plates or display, and
adds the set to your log. You confirm (or fix) the values and tap **Save**.

This is version 0.1, the foundation. More features come later.

## What's in it

- **Opens on the camera.** Tap the shutter to snap the machine, or hold it to record a short
  clip (up to 5 s) when the weight is hard to catch in one shot; a few frames from the clip are
  analysed. Your session, the coach's next step and a rest countdown float over the camera.
- **Sessions.** A set continues your session if it's within 2 hours of the session's first set
  (or within 30 minutes of your last set, so long workouts aren't split). Otherwise a new session
  starts. Library photos use the time they were taken.
- **Gym memory.** Every machine you log is remembered on the phone (Apple Vision feature prints).
  Next time it's recognised instantly, without an API key, along with your setup notes (seat
  height, pins) and last set. The API is then only needed to read the weight.
- **Review screen.** Machine, muscle group, weight, unit, reps and reps left in the tank,
  prefilled. Anything uncertain is highlighted in orange; the weight is never guessed.
- **Coach.** Pick your goal (build muscle, strength, muscular endurance, general fitness) and
  experience. After each set it suggests the next weight, reps, effort and rest, tracks weekly
  sets per muscle, and plans your next session from your best set. It **learns you**: after a few
  sets it measures how many reps you really get compared with the research average and tunes its
  weight changes, and it flags plateaus (no progress in 3 sessions). Every suggestion shows its
  evidence: see [docs/EVIDENCE.md](docs/EVIDENCE.md).
- **History**: sessions, and per exercise every set with your best highlighted. Swipe to edit or
  delete.
- **Next set** opens your next set of the same exercise with the coach's weight and reps filled in;
  adjust with the − and + and save. No photo needed.
- **Not sure which machine?** You get the likely options to pick from, plus "Something else".
- **Plate-loaded machines**: weigh one side and the app doubles it for the total.
- **Calorie tracker**: switch the camera to Food and snap your plate. Claude lists each food with
  its portion, calories and protein/carbs/fat, and asks up to 3 quick questions when something it
  can't see would change the total (cooking oil, sauce, a hidden portion). Adjust any portion and
  everything follows. No photo? Describe the meal. Food has its own history with a daily ring
  against your calorie and protein goals (Settings → Nutrition goals).
- **Fixed exercise list**: manual entry and photo recognition both pick from about 80 exercises,
  so the same exercise is never logged under two names.
- **Muscle parts, credited from research**: each exercise counts 100 % for the parts it targets.
  A helper muscle counts only the share of growth a study measured (flat bench: upper chest 51 %,
  triceps 51 %) and 0 % where no study measured growth. See [docs/EVIDENCE.md](docs/EVIDENCE.md).
- **Recovery**: a muscle part lights up on the body after you train it and clears once it has
  recovered: 2 days for upper body, 3 for legs, glutes and lower back, plus 1 after sets to failure.
- **Last time**: snap a machine you've used and you see every set from last time plus the weight
  to use today, one tap to fill it in.
- **Drop sets**: in "Next set", switch to Drop set; it's prefilled about 22 % lighter and counts as
  part of the set before it.
- **Zoom**: 0.5× / 1× / 2× buttons and pinch to zoom, so a whole machine fits in the photo.
- **Add by hand**: log a set without a photo, from the camera or the session screen.
- **Finish session** shows a summary (time, sets, volume, personal records) where you can still fix,
  delete or add sets before closing it.
- **Body**: a rotating, see-through anatomical body (male or female) lights up the 23 muscle parts
  you trained in the last 7 days. The body mesh is the CC0 MakeHuman base mesh; regenerate it with
  `python3 tools/body/build_body.py`.

Recognition uses the Claude API (vision). Photos are resized to 1024 px and JPEG-compressed
(quality 0.7) before upload. Everything else stays on the phone (SwiftData).

## What you need

- A **Mac** with **Xcode 16 or newer** (free on the Mac App Store).
- An **iPhone on iOS 17 or newer** and its cable.
- A free **Apple ID** (no paid developer account needed).
- An **Anthropic API key** with some credit: [console.anthropic.com](https://console.anthropic.com)
  → API Keys. Each photo costs roughly 1 to 4 US cents with Claude Opus 5.5 (an estimate), less with Sonnet or
  Haiku (switch in the app's Settings).

## Run it on your iPhone

1. **Get the code.** In Terminal:
   ```bash
   git clone https://github.com/Yassirgithubb/liftsnap.git
   cd liftsnap
   open LiftSnap.xcodeproj
   ```
   (Or on GitHub: **Code → Download ZIP**, unzip, double-click `LiftSnap.xcodeproj`.)

2. **Sign in with your Apple ID in Xcode.** Xcode → Settings → Accounts → **+** → Apple ID.

3. **Set up signing.** In Xcode's left sidebar click the blue **LiftSnap** project, select the
   **LiftSnap** target, open **Signing & Capabilities**:
   - Tick **Automatically manage signing**.
   - **Team**: pick your name (Personal Team).
   - **Bundle Identifier**: change `com.changeme.LiftSnap` to something unique to you, e.g.
     `com.yourname.liftsnap`. A free account rejects identifiers someone else already used.

4. **Prepare the iPhone.**
   - Plug it into the Mac and tap **Trust** on the phone.
   - Turn on Developer Mode: iPhone **Settings → Privacy & Security → Developer Mode → On**,
     then restart the phone when asked. (The option appears after the phone has been connected to
     Xcode once.)

5. **Run.** At the top of Xcode, pick your iPhone as the run destination and press **▶ Run**
   (⌘R). The first build takes a minute.

6. **Trust the app on the phone** (first time only). If the phone says "Untrusted Developer":
   **Settings → General → VPN & Device Management →** your Apple ID → **Trust**. Then open
   LiftSnap.

7. **Add your API key.** In LiftSnap open **Settings**, paste your key, tap **Save key**.

Done. Go to **Today → Snap a set**.

> **Free Apple ID limit:** apps installed this way stop opening after **7 days**. Plug the phone
> in and press Run in Xcode again to renew it (your data is kept). A paid Apple Developer account
> ($99/year) removes the limit and allows TestFlight.

### No Mac? Install from Windows

1. On GitHub open **Actions → iPhone install file (.ipa)**, click the latest green run and
   download **LiftSnap-ipa** (unzip it to get `LiftSnap.ipa`). To make a fresh one, click
   **Run workflow**.
2. On Windows install **iTunes** (from apple.com, not the Microsoft Store version if Sideloadly
   asks) and **[Sideloadly](https://sideloadly.io)**.
3. Plug in the iPhone, tap **Trust**, then in Sideloadly drag in `LiftSnap.ipa`, enter your Apple
   ID and press **Start**.
4. On the iPhone: **Settings → General → VPN & Device Management →** your Apple ID → **Trust**,
   and turn on **Settings → Privacy & Security → Developer Mode** if asked (restart required).
5. Open LiftSnap, add your API key in Settings.

With a free Apple ID the app must be reinstalled every 7 days (your data is kept).

### Try it in the Simulator

Pick any iPhone simulator and press Run. The simulator has no camera, so **Snap a set** opens
the photo library instead: drag a photo of a gym machine onto the simulator window to add it.

## Tips for good recognition

- Frame the **weight stack with the pin** (or the plates, or the display) and enough of the
  machine to tell what it is. A placard with the machine's name helps.
- Get close enough that the numbers on the stack are readable.
- Anything uncertain shows in orange: just fix it before saving.

## Project layout

```
LiftSnap/
  LiftSnapApp.swift              App entry, SwiftData container
  Models/                        Exercise, SetRecord (SwiftData), MuscleGroup, WeightUnit
  Services/
    MachineRecognitionService    Protocol + RecognitionResult + errors
    ClaudeRecognitionService     Claude API call, strict JSON schema, safe parsing
    KeychainService              API key storage
    ImageProcessing              Resize to 1024 px, JPEG 0.7
    AppSettings                  Model and unit preferences
  ViewModels/ReviewViewModel     Analyse → prefill → save flow
  Views/                         Home, Review, History, ExerciseHistory, EditSet, Settings, camera
docs/PROMPTS.md                  The build prompts this version was made from
project.yml                      Backup XcodeGen definition (only if the .xcodeproj won't open)
```

`MachineRecognitionService` is a protocol, so the recognition backend can be swapped later (for
example an on-device model) without touching the screens.

## How recognition works

`ClaudeRecognitionService` sends the photo to the Messages API (`claude-opus-5-5` by default) with
a system prompt that explains how to read a weight stack pin, plate-loaded machines and displays,
and a JSON schema (structured outputs) so the answer is always:

```json
{
  "machine_name": "Lat Pulldown",
  "muscle_group": "back",
  "weight": 55,
  "unit": "kg",
  "machine_confidence": 0.93,
  "weight_confidence": 0.81,
  "notes": "Pin in the 11th plate, labelled 55 kg."
}
```

`weight` is `null` when it can't be read. The app handles timeouts (60 s), offline, a rejected key,
rate limits and declined requests with a message and a **Try again** button, and you can always
fill the set in by hand.

## Continuous build

Every push to `main` builds the app for the iOS Simulator on GitHub Actions (see the **Actions**
tab). It only checks that the code compiles; it doesn't need your API key or Apple ID.

## Troubleshooting

- **"Failed to register bundle identifier"**: change the Bundle Identifier (step 3) to something
  more unique.
- **"Could not launch… untrusted developer"**: step 6.
- **The project won't open** (older Xcode): update to Xcode 16+, or run `brew install xcodegen &&
  xcodegen` in the folder to regenerate the project from `project.yml`.
- **"Your API key was rejected"**: re-paste the key in Settings, and check the console has credit.
