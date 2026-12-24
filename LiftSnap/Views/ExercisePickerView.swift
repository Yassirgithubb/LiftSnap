import SwiftUI
import SwiftData

/// Choose an exercise from the fixed list (plus ones you've already logged), with search.
struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var exercises: [Exercise]
    var selected: String = ""
    let onPick: (String) -> Void
    @State private var search = ""

    private func matches(_ name: String) -> Bool {
        search.isEmpty || name.localizedCaseInsensitiveContains(search)
    }

    private var yours: [Exercise] {
        exercises
            .filter { matches($0.name) }
            .sorted { ($0.latestSet?.date ?? .distantPast) > ($1.latestSet?.date ?? .distantPast) }
    }

    private func catalog(_ group: MuscleGroup) -> [CatalogExercise] {
        let have = Set(exercises.map { $0.name.lowercased() })
        return ExerciseCatalog.of(group).filter { matches($0.name) && !have.contains($0.name.lowercased()) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !yours.isEmpty {
                    Section("Your exercises") {
                        ForEach(yours) { exercise in
                            row(name: exercise.name, symbol: exercise.muscleGroup.symbol,
                                detail: summary(exercise.credits))
                        }
                    }
                }
                ForEach(MuscleGroup.allCases.filter { $0 != .other }) { group in
                    let entries = catalog(group)
                    if !entries.isEmpty {
                        Section(group.displayName) {
                            ForEach(entries) { entry in
                                row(name: entry.name, symbol: group.symbol, detail: summary(entry.pattern.credit.credits))
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search exercises")
            .navigationTitle("Choose exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(Color.brand)
    }

    private func row(name: String, symbol: String, detail: String) -> some View {
        Button {
            onPick(name)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(Color.brand).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(.primary)
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if name.caseInsensitiveCompare(selected) == .orderedSame {
                    Image(systemName: "checkmark").foregroundStyle(Color.brand)
                }
            }
        }
    }

    private func summary(_ credits: [MuscleRegion: Double]) -> String {
        MuscleRegion.allCases
            .filter { (credits[$0] ?? 0) > 0 }
            .sorted { (credits[$0] ?? 0) > (credits[$1] ?? 0) }
            .map { region in
                let v = credits[region] ?? 0
                return v >= 1 ? region.displayName : "\(region.displayName) \(Int((v * 100).rounded())) %"
            }
            .joined(separator: " · ")
    }
}
