import SwiftUI
import SwiftData

/// The current session: coach card, sets by exercise, weekly volume.
struct SessionView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SetRecord.date, order: .reverse) private var allSets: [SetRecord]
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner
    @State private var editing: SetRecord?
    @State private var addingSet: CapturedMedia?
    @State private var nextSetOf: SetRecord?
    @State private var showSummary = false

    private var prescription: Prescription { Prescription.make(goal: goal, experience: experience) }
    private var session: TrainingSession<SetRecord>? { SessionGrouping.openSession(allSets, date: \.date) }

    private struct ExerciseGroup: Identifiable {
        let name: String
        let sets: [SetRecord]
        var id: String { name }
    }

    private func groups(_ session: TrainingSession<SetRecord>) -> [ExerciseGroup] {
        var order: [String] = []
        var map: [String: [SetRecord]] = [:]
        for set in session.items {
            let name = set.exercise?.name ?? "Unknown"
            if map[name] == nil { order.append(name) }
            map[name, default: []].append(set)
        }
        return order.map { ExerciseGroup(name: $0, sets: map[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let session {
                    if let last = session.items.last,
                       let suggestion = CoachAdapter.suggestion(after: last, allSets: allSets, prescription: prescription) {
                        Section {
                            SuggestionCard(suggestion: suggestion, setDate: last.date) { editing = last }
                        } header: {
                            Text("Coach · \(last.exercise?.name ?? "last set")")
                        }
                    } else if let last = session.items.last, last.reps == nil {
                        Section("Coach") {
                            Button("Add reps to your last set to get a suggestion") { editing = last }
                        }
                    }

                    Section {
                        HStack {
                            stat("\(Int(Date.now.timeIntervalSince(session.start) / 60))", "min")
                            stat("\(session.items.count)", "sets")
                            stat("\(Set(session.items.compactMap { $0.exercise?.name }).count)", "exercises")
                        }
                    }

                    ForEach(groups(session)) { group in
                        Section {
                            ForEach(group.sets) { set in
                                SetRow(set: set)
                                    .contentShape(Rectangle())
                                    .onTapGesture { editing = set }
                                    .swipeActions {
                                        Button(role: .destructive) {
                                            context.delete(set)
                                            try? context.save()
                                        } label: { Label("Delete", systemImage: "trash") }
                                    }
                            }
                        } header: {
                            HStack {
                                Text(group.name)
                                Spacer()
                                if let last = group.sets.last {
                                    Button { nextSetOf = last } label: {
                                        Label("Next set", systemImage: "plus")
                                            .font(.caption.bold())
                                    }
                                    .textCase(nil)
                                }
                            }
                        }
                    }

                    Section {
                        Button {
                            addingSet = .manual()
                        } label: {
                            Label("Add an exercise by hand", systemImage: "square.and.pencil")
                        }
                    } footer: {
                        Text("Tap a set to edit it, swipe left to delete.")
                    }

                    Section("Muscles this week") {
                        BodyProgressView(compact: true)
                            .padding(.vertical, 8)
                    }
                } else {
                    ContentUnavailableView("No session yet",
                                           systemImage: "camera.viewfinder",
                                           description: Text("Snap your first machine to start a session. A new session starts after about 2 hours."))
                }
            }
            .navigationTitle(session.map { "Session · \($0.start.formatted(date: .omitted, time: .shortened))" } ?? "Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                if session != nil {
                    Button { showSummary = true } label: {
                        Label("Finish session", systemImage: "flag.checkered")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(BrandButtonStyle())
                    .padding()
                    .background(.ultraThinMaterial)
                }
            }
            .sheet(item: $editing) { set in EditSetView(set: set) }
            .sheet(item: $addingSet) { media in ReviewView(media: media) }
            .sheet(item: $nextSetOf) { last in
                NextSetSheet(previous: last,
                             suggestion: CoachAdapter.suggestion(after: last, allSets: allSets, prescription: prescription))
            }
            .sheet(isPresented: $showSummary) {
                SessionSummaryView { dismiss() }
            }
        }
        .tint(Color.brand)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.bold().monospacedDigit()).foregroundStyle(Color.brand)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
