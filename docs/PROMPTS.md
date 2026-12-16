# Build prompts

Version 0.1 of LiftSnap was built from these five prompts, in order. They're kept here so the app
can be rebuilt or extended the same way.

1. **Project setup.** Native iOS app in SwiftUI (iOS 17+, SwiftData), MVVM folders (Models, Views,
   ViewModels, Services). `Exercise` (name, muscleGroup: chest, back, shoulders, biceps, triceps,
   legs, glutes, core, other; machineName) and `SetRecord` (id, date, exercise, weight, unit kg/lb,
   optional reps, optional photo, confidence). Home screen with today's sets grouped by muscle
   group and a big "Snap a set" button.
2. **Camera capture.** Take a photo of the machine (camera, photo library as fallback), camera
   permission string, review screen with a loading state, photo compressed to max 1024 px, JPEG 0.7.
3. **Image recognition.** `MachineRecognitionService` protocol with
   `analyze(image) async throws -> RecognitionResult` (machineName, muscleGroup, weight, unit,
   confidence), implemented with the Claude API (vision) and a strict JSON-only prompt: identify
   the machine, its primary muscle group, read the weight from the pin, plates or display, and
   return null instead of guessing. API key in Keychain via a Settings screen. Safe parsing,
   error and timeout handling.
4. **Confirm and save.** Editable prefilled fields (machine, muscle group, weight, unit, reps),
   low-confidence (< 0.7) fields highlighted in orange, Save creates a SetRecord, and "Same again"
   repeats the last set without a photo.
5. **History.** Sessions by date, per-exercise set lists with the max weight highlighted, swipe to
   edit and delete, then a review pass for bugs, crashes and missing error states.

## Ideas for the next prompts

- Rest timer that starts after each saved set.
- Charts of weight over time per exercise (Swift Charts).
- Workout templates and progressive-overload suggestions.
- Export to CSV / Apple Health.
- iCloud sync (SwiftData + CloudKit).
