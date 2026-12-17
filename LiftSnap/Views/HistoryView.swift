import SwiftUI
import SwiftData

struct HistoryView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case sessions = "Sessions"
        case exercises = "Exercises"
        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var context
    @Query(sort: \SetRecord.date, order: .reverse) private var sets: [SetRecord]
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    @State private var mode: Mode = .sessions
    @State private var editing: SetRecord?

    @Environment(\.dismiss) private var dismiss

    private struct DaySection: Identifiable {
        let day: Date
        let end: Date
        let sets: [SetRecord]
        var id: Date { day }
    }

    /// Gym sessions (not calendar days), newest first.
    private var days: [DaySection] {
        SessionGrouping.group(sets, date: \.date).map {
            DaySection(day: $0.start, end: $0.end, sets: $0.items.reversed())
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("View", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if sets.isEmpty {
                    ContentUnavailableView("No history yet",
                                           systemImage: "clock",
                                           description: Text("Sets you save will show up here."))
                } else {
                    switch mode {
                    case .sessions: sessionsList
                    case .exercises: exercisesList
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $editing) { set in
                EditSetView(set: set)
            }
        }
    }

    @ViewBuilder
    private var sessionsList: some View {
        ForEach(days) { day in
            Section {
                ForEach(day.sets) { set in
                    SetRow(set: set)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { delete(set) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button { editing = set } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                }
            } header: {
                HStack {
                    Text(day.day, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                    Spacer()
                    Text(sessionSummary(day.sets))
                }
            }
        }
    }

    @ViewBuilder
    private var exercisesList: some View {
        ForEach(exercises) { exercise in
            NavigationLink {
                ExerciseHistoryView(exercise: exercise)
            } label: {
                HStack {
                    Image(systemName: exercise.muscleGroup.symbol)
                        .frame(width: 28)
                    VStack(alignment: .leading) {
                        Text(exercise.name).font(.headline)
                        Text("\(exercise.muscleGroup.displayName) · \(exercise.sets.count) sets")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let best = exercise.bestSet {
                        Label(best.weightText, systemImage: "trophy.fill")
                            .font(.subheadline.monospacedDigit())
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    context.delete(exercise)
                    try? context.save()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func sessionSummary(_ sets: [SetRecord]) -> String {
        let groups = Set(sets.compactMap { $0.exercise?.muscleGroup.displayName }).sorted()
        return "\(sets.count) sets · " + groups.joined(separator: ", ")
    }

    private func delete(_ set: SetRecord) {
        context.delete(set)
        try? context.save()
    }
}
