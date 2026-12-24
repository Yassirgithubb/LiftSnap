import SwiftUI
import SwiftData
import PhotosUI
import ImageIO

/// The app opens here: full-screen camera. Tap to snap, hold to record a short clip.
struct CameraHomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \SetRecord.date, order: .reverse) private var allSets: [SetRecord]
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner

    @State private var camera = CameraController()
    @State private var capture: CapturedMedia?
    @State private var isProcessing = false
    @State private var showSession = false
    @State private var showHistory = false
    @State private var showFoodHistory = false
    @State private var mealCapture: CapturedMedia?
    @AppStorage(AppSettings.cameraModeKey) private var mode: CameraMode = .gym
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @AppStorage(AppSettings.calorieGoalKey) private var calorieGoal = 0
    @State private var showSettings = false
    @State private var showLibrary = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var nextSetOf: SetRecord?
    @State private var showBody = false
    /// Bumped when a session may have been finished, so the session pill refreshes.
    @State private var breaksVersion = 0
    @State private var flash = false
    @State private var pinchStart: Double?

    private var prescription: Prescription { Prescription.make(goal: goal, experience: experience) }

    private var openSession: TrainingSession<SetRecord>? {
        _ = breaksVersion
        return SessionGrouping.openSession(allSets, date: \.date)
    }

    private var lastSet: SetRecord? { openSession?.items.last }

    private var sheetOpen: Bool {
        capture != nil || showSession || showHistory || showSettings || nextSetOf != nil || showBody
            || mealCapture != nil || showFoodHistory
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            cameraLayer.ignoresSafeArea()
            Color.white.opacity(flash ? 0.8 : 0).ignoresSafeArea().allowsHitTesting(false)

            VStack(spacing: 12) {
                topBar
                if mode == .gym, let last = lastSet,
                   let suggestion = CoachAdapter.suggestion(after: last, allSets: allSets, prescription: prescription) {
                    CoachPill(suggestion: suggestion, setDate: last.date, exerciseName: last.exercise?.name ?? "")
                        .onTapGesture { showSession = true }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                if camera.state == .running { zoomControl }
                modeSwitch
                if isProcessing {
                    ProgressView("Preparing clip…").tint(.white).foregroundStyle(.white)
                } else {
                    Text(camera.isRecording ? "Recording, release to stop" : (mode == .food ? "Snap your plate from above" : "Tap to snap · Hold for a video"))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .shadow(radius: 4)
                }
                bottomBar
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: startCamera)
        .onChange(of: sheetOpen) { _, open in open ? camera.stop() : camera.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && !sheetOpen { camera.start() } else if phase != .active { camera.stop() }
        }
        .sheet(item: $capture) { media in ReviewView(media: media) }
        .sheet(item: $nextSetOf) { last in
            NextSetSheet(previous: last,
                         suggestion: CoachAdapter.suggestion(after: last, allSets: allSets, prescription: prescription))
        }
        .sheet(isPresented: $showBody) {
            NavigationStack {
                ScrollView { BodyProgressView().padding() }
                    .navigationTitle("Your week")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showBody = false } }
                    }
            }
            .tint(Color.brand)
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showSession, onDismiss: { breaksVersion += 1 }) { SessionView() }
        .sheet(isPresented: $showHistory) { HistoryView() }
        .sheet(isPresented: $showFoodHistory) { HistoryView(food: true) }
        .sheet(item: $mealCapture) { media in MealReviewView(media: media) }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    route(CapturedMedia(images: [image], isVideo: false, date: Self.photoDate(data) ?? .now))
                }
                pickerItem = nil
            }
        }
    }

    // MARK: Layers

    @ViewBuilder
    private var cameraLayer: some View {
        switch camera.state {
        case .running, .idle:
            CameraPreview(session: camera.session)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            if pinchStart == nil { pinchStart = camera.zoom }
                            camera.setZoom((pinchStart ?? 1) * value.magnification)
                        }
                        .onEnded { _ in pinchStart = nil }
                )
        case .denied:
            placeholder(icon: "camera.fill",
                        text: "LiftSnap needs the camera to snap your sets.",
                        button: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        case .unavailable:
            placeholder(icon: "camera.metering.unknown",
                        text: "No camera here (Simulator?). Pick a photo instead.",
                        button: "Choose photo") { showLibrary = true }
        }
    }

    private func placeholder(icon: String, text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon).font(.system(size: 44)).foregroundStyle(Color.brand)
            Text(text).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8))
            Button(button, action: action).buttonStyle(BrandButtonStyle())
        }
        .padding(40)
    }

    /// 0.5× · 1× · 2×, like the Camera app. Pinch anywhere for anything in between.
    private var zoomControl: some View {
        let stops = (camera.minZoom < 0.99 ? [camera.minZoom] : []) + [1, 2].filter { $0 <= camera.maxZoom }
        let nearest = stops.min { abs($0 - camera.zoom) < abs($1 - camera.zoom) } ?? 1
        return HStack(spacing: 6) {
            ForEach(stops, id: \.self) { stop in
                let active = stop == nearest
                Button {
                    camera.setZoom(stop, animated: true)
                } label: {
                    Text(active ? Self.zoomText(camera.zoom) + "×" : Self.zoomText(stop))
                        .font(.system(size: active ? 13 : 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(active ? Color.brand : .white)
                        .frame(width: active ? 40 : 32, height: active ? 40 : 32)
                        .background(.black.opacity(0.45), in: Circle())
                }
                .accessibilityLabel("Zoom \(Self.zoomText(stop)) times")
            }
        }
        .padding(5)
        .background(.ultraThinMaterial.opacity(0.6), in: Capsule())
        .animation(.snappy, value: nearest)
    }

    static func zoomText(_ value: Double) -> String {
        if value < 1 { return String(format: "%.1f", value).replacingOccurrences(of: "0.", with: ".") }
        return value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private var topBar: some View {
        HStack {
            GlassIconButton(systemImage: "clock.arrow.circlepath", label: "History") { showHistory = true }
            Spacer()
            if mode == .food {
                Button { showFoodHistory = true } label: { CaloriePill(meals: meals, goal: calorieGoal) }
            } else {
                Button { showSession = true } label: { SessionPill(session: openSession) }
            }
            Spacer()
            GlassIconButton(systemImage: "gearshape.fill", label: "Settings") { showSettings = true }
        }
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        HStack {
            HStack(spacing: 12) {
                GlassIconButton(systemImage: "photo.on.rectangle", label: "Choose from photo library") { showLibrary = true }
                GlassIconButton(systemImage: "square.and.pencil", label: mode == .food ? "Add a meal by hand" : "Add a set by hand") {
                    route(.manual())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ShutterButton(
                isRecording: camera.isRecording,
                recordingStarted: camera.recordingStarted,
                onTap: { snap() },
                onHoldStart: { camera.startRecording() },
                onHoldEnd: { camera.stopRecording() }
            )
            .disabled(isProcessing)

            HStack(spacing: 12) {
                if mode == .food {
                    GlassIconButton(systemImage: "chart.pie.fill", label: "Today's food") { showFoodHistory = true }
                } else {
                GlassIconButton(systemImage: "figure.arms.open", label: "Body progress this week") { showBody = true }
                Button { nextSetOf = lastSet } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                        Text("Next set")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(lastSet == nil ? .white.opacity(0.4) : Color.brandInk)
                    .frame(width: 52, height: 52)
                    .background(lastSet == nil ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.brand), in: Circle())
                }
                .disabled(lastSet == nil)
                .accessibilityLabel("Next set of the same exercise, with the coach's weight and reps filled in")
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // MARK: Actions

    private func startCamera() {
        camera.onPhoto = { image in
            route(CapturedMedia(images: [image], isVideo: false, date: .now))
        }
        camera.onVideo = { url in
            isProcessing = true
            let date = Date.now
            Task { @MainActor in
                let frames = await VideoFrames.extract(from: url)
                isProcessing = false
                if !frames.isEmpty { route(CapturedMedia(images: frames, isVideo: true, date: date)) }
            }
        }
        camera.start()
    }

    /// Sends a photo, clip or manual entry to the gym or food screen, by camera mode.
    private func route(_ media: CapturedMedia) {
        if mode == .food { mealCapture = media } else { capture = media }
    }

    /// GYM · FOOD, like the mode names under a camera's shutter.
    private var modeSwitch: some View {
        HStack(spacing: 4) {
            ForEach(CameraMode.allCases) { option in
                Button {
                    withAnimation(.snappy) { mode = option }
                } label: {
                    Label(option.label, systemImage: option.symbol)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(mode == option ? Color.brandInk : .white)
                        .background(mode == option ? AnyShapeStyle(Color.brand) : AnyShapeStyle(.clear), in: Capsule())
                }
                .accessibilityAddTraits(mode == option ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .sensoryFeedback(.selection, trigger: mode)
    }

    private func snap() {
        guard camera.state == .running else {
            showLibrary = true
            return
        }
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        withAnimation(.easeIn(duration: 0.25).delay(0.08)) { flash = false }
        camera.takePhoto()
    }

    /// When a library photo was taken, so it lands in the right session.
    static func photoDate(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        guard let date = formatter.date(from: text), date <= .now,
              date > .now.addingTimeInterval(-7 * 24 * 3600) else { return nil }
        return date
    }
}

/// "Session · 42 min · 6 sets" or "New session".
struct SessionPill: View {
    let session: TrainingSession<SetRecord>?

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(session == nil ? Color.white.opacity(0.5) : Color.brand)
                .frame(width: 8, height: 8)
            if let session {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let minutes = Int(context.date.timeIntervalSince(session.start) / 60)
                    Text("Session · \(minutes) min · \(session.items.count) set\(session.items.count == 1 ? "" : "s")")
                }
            } else {
                Text("New session")
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
    }
}

/// Compact coach suggestion over the camera.
struct CoachPill: View {
    let suggestion: CoachSuggestion
    let setDate: Date
    let exerciseName: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(Color.brandInk)
                .frame(width: 40, height: 40)
                .background(Color.brand, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(exerciseName.isEmpty ? suggestion.headline : "\(exerciseName): \(suggestion.headline)")
                    .font(.subheadline.bold())
                    .lineLimit(1)
                if suggestion.action == .nextSet {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let ready = setDate.addingTimeInterval(TimeInterval(suggestion.restSeconds.lowerBound))
                        if context.date < ready {
                            (Text("Rest ") + Text(timerInterval: context.date...ready, countsDown: true)
                                + Text(" · \(suggestion.repRange.lowerBound)–\(suggestion.repRange.upperBound) reps"))
                                .foregroundStyle(.orange)
                        } else {
                            Text("Go · \(suggestion.repRange.lowerBound)–\(suggestion.repRange.upperBound) reps, \(SetCoach.rirText(suggestion.rirRange)) left")
                                .foregroundStyle(Color.brand)
                        }
                    }
                    .font(.caption.monospacedDigit())
                } else {
                    Text(suggestion.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
}

enum CameraMode: String, CaseIterable, Identifiable {
    case gym, food
    var id: String { rawValue }
    var label: String { self == .gym ? "Gym" : "Food" }
    var symbol: String { self == .gym ? "dumbbell.fill" : "fork.knife" }
}

/// "1,240 / 2,400 kcal today".
struct CaloriePill: View {
    let meals: [Meal]
    let goal: Int

    var body: some View {
        let today = DayNutrition(meals.filter { Calendar.current.isDateInToday($0.date) })
        HStack(spacing: 6) {
            Image(systemName: "flame.fill").foregroundStyle(Color.carbs)
            Text(goal > 0 ? "\(Int(today.kcal.rounded())) / \(goal) kcal" : "\(Int(today.kcal.rounded())) kcal today")
                .monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
    }
}
