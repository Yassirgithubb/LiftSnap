import SwiftUI
import SwiftData
import PhotosUI
import AVFoundation

struct HomeView: View {
    @Environment(\.modelContext) private var context

    @Query private var todaySets: [SetRecord]
    @Query private var lastSets: [SetRecord]
    @Query private var weekSets: [SetRecord]
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner

    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var showCameraDenied = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var pendingImage: UIImage?
    @State private var capture: CapturedPhoto?
    @State private var hasAPIKey = true
    @State private var repeatCount = 0
    @State private var editing: SetRecord?

    init() {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        _todaySets = Query(filter: #Predicate<SetRecord> { $0.date >= startOfDay },
                           sort: \SetRecord.date, order: .reverse)
        var last = FetchDescriptor<SetRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        last.fetchLimit = 1
        _lastSets = Query(last)
        let weekStart = Calendar.current.date(byAdding: .day, value: -7, to: startOfDay) ?? startOfDay
        _weekSets = Query(filter: #Predicate<SetRecord> { $0.date >= weekStart }, sort: \SetRecord.date)
    }

    private struct GroupSection: Identifiable {
        let group: MuscleGroup
        let sets: [SetRecord]
        var id: MuscleGroup { group }
    }

    private var sections: [GroupSection] {
        let grouped = Dictionary(grouping: todaySets) { $0.exercise?.muscleGroup ?? .other }
        return MuscleGroup.allCases.compactMap { group in
            grouped[group].map { GroupSection(group: group, sets: $0) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let last = lastSets.first, Calendar.current.isDateInToday(last.date),
                   let suggestion = CoachAdapter.suggestion(
                       after: last, recentSets: weekSets,
                       prescription: Prescription.make(goal: goal, experience: experience)) {
                    Section {
                        SuggestionCard(suggestion: suggestion, setDate: last.date) {
                            editing = last
                        }
                    } header: {
                        Text("Coach · \(last.exercise?.name ?? "last set") · \(goal.title)")
                    }
                } else if let last = lastSets.first, Calendar.current.isDateInToday(last.date), last.reps == nil {
                    Section("Coach") {
                        Button("Add reps to your last set to get a suggestion") { editing = last }
                    }
                }

                Section {
                    actions
                } footer: {
                    if !hasAPIKey {
                        Text("Add your Anthropic API key in Settings so LiftSnap can read the machine. Until then you can enter sets by hand after snapping.")
                    }
                }

                if todaySets.isEmpty {
                    ContentUnavailableView("No sets yet today",
                                           systemImage: "camera.viewfinder",
                                           description: Text("Snap a photo of the machine after each set."))
                }

                ForEach(sections) { section in
                    Section {
                        ForEach(section.sets) { set in
                            SetRow(set: set)
                                .contentShape(Rectangle())
                                .onTapGesture { editing = set }
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(section.sets[index]) }
                            try? context.save()
                        }
                    } header: {
                        Label("\(section.group.displayName) · \(section.sets.count) sets", systemImage: section.group.symbol)
                    }
                }
            }
            .navigationTitle("Today")
            .onAppear { hasAPIKey = KeychainService.load(.anthropicAPIKey) != nil }
            .sensoryFeedback(.success, trigger: repeatCount)
            .fullScreenCover(isPresented: $showCamera, onDismiss: presentPendingImage) {
                CameraPicker { image in pendingImage = image }
                    .ignoresSafeArea()
            }
            .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        capture = CapturedPhoto(image: image)
                    }
                    pickerItem = nil
                }
            }
            .sheet(item: $capture) { photo in
                ReviewView(image: photo.image)
            }
            .sheet(item: $editing) { set in
                EditSetView(set: set)
            }
            .alert("Camera access is off", isPresented: $showCameraDenied) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Use photo library") { showLibrary = true }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow camera access for LiftSnap in Settings to snap your sets.")
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: startCapture) {
            Label("Snap a set", systemImage: "camera.fill")
                .font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 60)
        }
        .buttonStyle(.borderedProminent)
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

        HStack {
            Button {
                repeatLastSet()
            } label: {
                VStack(spacing: 2) {
                    Label("Same again", systemImage: "arrow.clockwise")
                        .font(.headline)
                    if let last = lastSets.first {
                        Text("\(last.exercise?.name ?? "Last set") · \(last.summary)")
                            .font(.caption)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .disabled(lastSets.first == nil)

            Button {
                showLibrary = true
            } label: {
                Image(systemName: "photo.on.rectangle")
                    .frame(minWidth: 32, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Choose from photo library")
        }
    }

    private func startCapture() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            // Simulator or device without camera.
            showLibrary = true
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { showCamera = true } else { showCameraDenied = true }
                }
            }
        default:
            showCameraDenied = true
        }
    }

    private func presentPendingImage() {
        guard let image = pendingImage else { return }
        pendingImage = nil
        capture = CapturedPhoto(image: image)
    }

    private func repeatLastSet() {
        guard let last = lastSets.first else { return }
        let record = SetRecord(weight: last.weight, unit: last.unit, reps: last.reps, rir: last.rir, photo: nil, confidence: 1)
        context.insert(record)
        record.exercise = last.exercise
        try? context.save()
        repeatCount += 1
    }
}
