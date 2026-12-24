import SwiftUI
import SwiftData

/// History as an agenda: a month calendar, and the sessions of the day you tap.
struct HistoryView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case calendar = "Calendar"
        case body = "Body"
        case exercises = "Exercises"
        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SetRecord.date, order: .reverse) private var sets: [SetRecord]
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    enum Area: String, CaseIterable, Identifiable {
        case gym = "Gym"
        case food = "Food"
        var id: String { rawValue }
    }

    @State private var area: Area
    @State private var mode: Mode = .calendar

    init(food: Bool = false) {
        _area = State(initialValue: food ? .food : .gym)
    }
    @State private var month = Date.now
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var editing: SetRecord?
    @State private var pendingDelete: PendingDelete?

    /// Something waiting for the user to confirm deletion.
    struct PendingDelete: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let sets: [SetRecord]
        var exercise: Exercise?
    }

    private var sessions: [TrainingSession<SetRecord>] {
        SessionGrouping.group(sets, date: \.date)
    }

    private var sessionsPerDay: [Date: Int] {
        Dictionary(grouping: sessions) { Calendar.current.startOfDay(for: $0.start) }.mapValues(\.count)
    }

    private var sessionsOfSelectedDay: [TrainingSession<SetRecord>] {
        sessions
            .filter { Calendar.current.isDate($0.start, inSameDayAs: selectedDay) }
            .sorted { $0.start < $1.start }
    }

    var body: some View {
        NavigationStack {
            List {
                VStack(spacing: 10) {
                    Picker("History", selection: $area) {
                        Label("Gym", systemImage: "dumbbell.fill").tag(Area.gym)
                        Label("Food", systemImage: "fork.knife").tag(Area.food)
                    }
                    .pickerStyle(.segmented)
                    if area == .gym {
                        Picker("View", selection: $mode) {
                            ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if area == .food {
                    FoodHistoryContent(month: $month, selectedDay: $selectedDay)
                } else {
                    switch mode {
                    case .calendar: calendarContent
                    case .body:
                        Section {
                            BodyProgressView()
                                .padding(.vertical, 8)
                        }
                    case .exercises: exercisesList
                    }
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if mode == .calendar || area == .food {
                        Button("Today") {
                            month = .now
                            selectedDay = Calendar.current.startOfDay(for: .now)
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $editing) { set in EditSetView(set: set) }
            .confirmationDialog(pendingDelete?.title ?? "", isPresented: Binding(
                get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
            ), titleVisibility: .visible, presenting: pendingDelete) { item in
                Button("Delete", role: .destructive) { performDelete(item) }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text(item.message)
            }
        }
        .tint(Color.brand)
    }

    // MARK: Calendar

    @ViewBuilder
    private var calendarContent: some View {
        Section {
            MonthCalendar(month: $month, selected: $selectedDay, sessionsPerDay: sessionsPerDay)
        }

        let daySessions = sessionsOfSelectedDay
        if daySessions.isEmpty {
            Section {
                Text(Calendar.current.isDateInToday(selectedDay) ? "No training yet today." : "No training on this day.")
                    .foregroundStyle(.secondary)
            } header: {
                dayHeader(count: 0)
            }
        } else {
            ForEach(Array(daySessions.enumerated()), id: \.element.start) { index, session in
                Section {
                    sessionSummary(session)
                    ForEach(exerciseGroups(session), id: \.name) { group in
                        Text(group.name)
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.brand)
                            .listRowSeparator(.hidden, edges: .bottom)
                        ForEach(group.sets) { set in
                            SetRow(set: set)
                                .contentShape(Rectangle())
                                .onTapGesture { editing = set }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        delete([set])
                                    } label: { Label("Delete", systemImage: "trash") }
                                    Button { editing = set } label: { Label("Edit", systemImage: "pencil") }
                                        .tint(.blue)
                                }
                        }
                    }
                } header: {
                    if index == 0 { dayHeader(count: daySessions.count) }
                }
            }
        }
    }

    private func dayHeader(count: Int) -> some View {
        HStack {
            Text(selectedDay, format: .dateTime.weekday(.wide).day().month(.wide))
            Spacer()
            if count > 0 {
                Menu {
                    Button("Delete this day", systemImage: "trash", role: .destructive) {
                        let daySets = sessionsOfSelectedDay.flatMap(\.items)
                        pendingDelete = PendingDelete(
                            title: "Delete this day?",
                            message: "All \(daySets.count) sets from \(count) session\(count == 1 ? "" : "s") on this day will be deleted. This can't be undone.",
                            sets: daySets)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Day options")
            }
        }
    }

    private func sessionSummary(_ session: TrainingSession<SetRecord>) -> some View {
        let minutes = max(1, Int(session.duration / 60))
        let groups = Set(session.items.compactMap { $0.exercise?.muscleGroup.displayName }).sorted()
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(session.start.formatted(date: .omitted, time: .shortened)) – \(session.end.formatted(date: .omitted, time: .shortened))")
                    .font(.headline)
                Text("\(minutes) min · \(session.items.count) set\(session.items.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !groups.isEmpty {
                    Text(groups.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(Color.brand)
                }
            }
            Spacer()
            Menu {
                Button("Delete session", systemImage: "trash", role: .destructive) {
                    pendingDelete = PendingDelete(
                        title: "Delete this session?",
                        message: "All \(session.items.count) sets from this session will be deleted. This can't be undone.",
                        sets: session.items)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
            }
            .accessibilityLabel("Session options")
        }
        .padding(.vertical, 4)
    }

    private struct ExerciseGroup {
        let name: String
        let sets: [SetRecord]
    }

    private func exerciseGroups(_ session: TrainingSession<SetRecord>) -> [ExerciseGroup] {
        var order: [String] = []
        var map: [String: [SetRecord]] = [:]
        for set in session.items.sorted(by: { $0.date < $1.date }) {
            let name = set.exercise?.name ?? "Unknown exercise"
            if map[name] == nil { order.append(name) }
            map[name, default: []].append(set)
        }
        return order.map { ExerciseGroup(name: $0, sets: map[$0] ?? []) }
    }

    // MARK: Exercises

    @ViewBuilder
    private var exercisesList: some View {
        if exercises.isEmpty {
            ContentUnavailableView("No exercises yet", systemImage: "dumbbell",
                                   description: Text("Exercises you log will show up here."))
        }
        ForEach(exercises) { exercise in
            NavigationLink {
                ExerciseHistoryView(exercise: exercise)
            } label: {
                HStack {
                    Image(systemName: exercise.muscleGroup.symbol)
                        .foregroundStyle(Color.brand)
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
                    }
                }
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    pendingDelete = PendingDelete(
                        title: "Delete \(exercise.name)?",
                        message: "The exercise, its \(exercise.sets.count) sets and what LiftSnap remembers about this machine will be deleted. This can't be undone.",
                        sets: [], exercise: exercise)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    // MARK: Deleting

    private func delete(_ items: [SetRecord]) {
        for set in items { context.delete(set) }
        try? context.save()
    }

    private func performDelete(_ item: PendingDelete) {
        delete(item.sets)
        if let exercise = item.exercise {
            context.delete(exercise)
            try? context.save()
        }
        pendingDelete = nil
    }
}
