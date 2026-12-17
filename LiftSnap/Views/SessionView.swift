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
                        Section(group.name) {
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
                        }
                    }

                    if let weekly = prescription.weeklySetsPerMuscle {
                        Section("This week, sets per muscle (target \(weekly)+)") {
                            WeeklyVolumeView(sets: allSets, target: weekly)
                        }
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
            .sheet(item: $editing) { set in EditSetView(set: set) }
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

/// Bars of sets per muscle group over the last 7 days.
struct WeeklyVolumeView: View {
    let sets: [SetRecord]
    let target: Int

    var body: some View {
        let weekStart = Date.now.addingTimeInterval(-7 * 24 * 3600)
        let counts = Dictionary(grouping: sets.filter { $0.date > weekStart }) { $0.exercise?.muscleGroup ?? .other }
            .mapValues(\.count)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(MuscleGroup.allCases.filter { $0 != .other || counts[.other] != nil }) { group in
                let count = counts[group] ?? 0
                HStack(spacing: 10) {
                    Text(group.displayName).font(.caption).frame(width: 70, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.08))
                            Capsule()
                                .fill(count >= target ? Color.brand : Color.brand.opacity(0.45))
                                .frame(width: geo.size.width * min(1, Double(count) / Double(target)))
                        }
                    }
                    .frame(height: 8)
                    Text("\(count)").font(.caption.monospacedDigit()).frame(width: 24, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
