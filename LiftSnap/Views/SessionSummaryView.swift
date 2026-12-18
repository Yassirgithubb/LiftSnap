import SwiftUI
import SwiftData

/// End of a session: what you did, personal records, and a last chance to fix sets.
struct SessionSummaryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SetRecord.date, order: .reverse) private var allSets: [SetRecord]
    @State private var editing: SetRecord?
    @State private var addingSet: CapturedMedia?
    @State private var finished = false
    var onFinish: () -> Void = {}

    private var session: TrainingSession<SetRecord>? { SessionGrouping.openSession(allSets, date: \.date) }

    var body: some View {
        NavigationStack {
            List {
                if let session {
                    Section {
                        HStack {
                            stat("\(max(1, Int(Date.now.timeIntervalSince(session.start) / 60)))", "minutes")
                            stat("\(session.items.count)", "sets")
                            stat(volumeText(session), "volume")
                        }
                    }

                    let records = personalRecords(session)
                    if !records.isEmpty {
                        Section("Personal records") {
                            ForEach(records, id: \.self) { text in
                                Label(text, systemImage: "trophy.fill").foregroundStyle(.yellow)
                            }
                        }
                    }

                    Section {
                        ForEach(session.items.sorted { $0.date < $1.date }) { set in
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
                        Button {
                            addingSet = .manual(date: session.end.addingTimeInterval(60))
                        } label: {
                            Label("Add a set you forgot", systemImage: "plus.circle.fill")
                        }
                    } header: {
                        Text("Sets")
                    } footer: {
                        Text("Tap a set to fix it, swipe left to delete.")
                    }

                    Section("Muscles this week") {
                        BodyProgressView(compact: true)
                            .padding(.vertical, 8)
                    }
                } else {
                    ContentUnavailableView("No open session", systemImage: "checkmark.circle",
                                           description: Text("Your session is finished. Snap a machine to start a new one."))
                }
            }
            .navigationTitle("Finish session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not yet") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                if session != nil {
                    Button(action: finish) {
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
            .sensoryFeedback(.success, trigger: finished)
        }
        .tint(Color.brand)
    }

    private func finish() {
        SessionBreaks.add(max(.now, session?.end ?? .now))
        finished = true
        onFinish()
        dismiss()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.bold().monospacedDigit()).foregroundStyle(Color.brand)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Total weight × reps, in the unit you use most.
    private func volumeText(_ session: TrainingSession<SetRecord>) -> String {
        let kg = session.items.reduce(0.0) { $0 + $1.weightInKg * Double($1.reps ?? 0) }
        if AppSettings.defaultUnit == .lb {
            return "\(Int(kg / 0.45359237).formatted()) lb"
        }
        return "\(Int(kg).formatted()) kg"
    }

    /// Exercises where a set in this session beat your best estimated max before it.
    private func personalRecords(_ session: TrainingSession<SetRecord>) -> [String] {
        let p = AppSettings.prescription
        var result: [String] = []
        let exercises = Set(session.items.compactMap { $0.exercise })
        for exercise in exercises {
            func e1rm(_ s: SetRecord) -> Double {
                guard let reps = s.reps else { return 0 }
                return PersonalModel.e1RM(weight: s.weightInKg, reps: reps, rir: s.rir, defaultRIR: p.targetRIR)
            }
            let before = exercise.sets.filter { $0.date < session.start }.map(e1rm).max() ?? 0
            guard before > 0, let best = session.items.filter({ $0.exercise == exercise }).max(by: { e1rm($0) < e1rm($1) }),
                  e1rm(best) > before * 1.005 else { continue }
            result.append("\(exercise.name): \(best.summary)")
        }
        return result.sorted()
    }
}
