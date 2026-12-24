import SwiftUI
import SwiftData

/// This week's training on a rotating anatomical body, with sets per muscle and per part.
struct BodyProgressView: View {
    @Query(sort: \SetRecord.date, order: .reverse) private var sets: [SetRecord]
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner
    @AppStorage("bodyStyle") private var style: BodyMesh.Style = .male
    var compact = false
    @State private var expanded: MuscleGroup?

    private var target: Double {
        Double(Prescription.make(goal: goal, experience: experience).weeklySetsPerMuscle ?? 10)
    }

    var body: some View {
        let volume = CoachAdapter.weeklyVolume(sets)
        let regions = CoachAdapter.weeklyRegionVolume(sets)
        let recovering = CoachAdapter.recovering(sets)
        let trained = MuscleGroup.allCases.filter { $0 != .other && (volume[$0] ?? 0) > 0 }.count
        // A part lights up while it's recovering and clears once its rest time has passed.
        let glow: [MuscleRegion: Double] = recovering.reduce(into: [:]) { result, entry in
            result[entry.key] = max(0.3, min(1, (regions[entry.key] ?? 0) / target))
        }

        VStack(spacing: 16) {
            ZStack(alignment: .bottom) {
                RadialGradient(colors: [Color.brand.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 240)
                BodyFigureView(intensity: glow, style: style)
                HStack {
                    Text("Drag to turn").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Picker("Body", selection: $style) {
                        ForEach(BodyMesh.Style.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                }
                .padding(.bottom, 4)
            }
            .frame(height: compact ? 300 : 430)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Body showing the muscle parts trained in the last 7 days")

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lit up: still recovering").font(.headline)
                    Text("\(trained) of 8 muscle groups trained in 7 days · goal \(Int(target)) sets each")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(spacing: 12) {
                ForEach(MuscleGroup.allCases.filter { $0 != .other }) { group in
                    groupRow(group, value: volume[group] ?? 0, regions: regions,
                             readyAt: MuscleRegion.of(group).compactMap { recovering[$0]?.readyAt }.max())
                }
            }

            if !compact {
                Text("A muscle part lights up after you train it and clears once it has recovered: 2 days for upper body, 3 for legs, glutes and lower back, one more after sets to failure (Morán-Navarro 2017). Bars count the last 7 days. Helper muscles count only the share of growth a study measured, otherwise 0. Tap a muscle for its parts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func groupRow(_ group: MuscleGroup, value: Double, regions: [MuscleRegion: Double], readyAt: Date?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.snappy) { expanded = expanded == group ? nil : group }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: group.symbol)
                        .frame(width: 22)
                        .foregroundStyle(value > 0 ? Color.brand : .secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(group.displayName).font(.subheadline)
                        Text(readyAt.map { "Ready " + Self.readyText($0) } ?? (value > 0 ? "Ready" : "Not trained"))
                            .font(.caption2)
                            .foregroundStyle(readyAt == nil ? Color.secondary : Color.orange)
                            .lineLimit(1)
                    }
                    .frame(width: 92, alignment: .leading)
                    bar(value)
                    Text(SetCoach.setCount(value))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(value >= target ? Color.brand : .primary)
                        .frame(width: 36, alignment: .trailing)
                    Image(systemName: "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(expanded == group ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if expanded == group {
                VStack(spacing: 6) {
                    ForEach(MuscleRegion.of(group)) { region in
                        let v = regions[region] ?? 0
                        HStack(spacing: 10) {
                            Text(region.displayName)
                                .font(.caption)
                                .foregroundStyle(v > 0 ? .primary : .secondary)
                                .lineLimit(1)
                                .frame(width: 140, alignment: .leading)
                            bar(v, height: 5)
                            Text(SetCoach.setCount(v))
                                .font(.caption.monospacedDigit())
                                .frame(width: 30, alignment: .trailing)
                        }
                    }
                }
                .padding(.leading, 32)
                .transition(.opacity)
            }
        }
    }

    static func readyText(_ date: Date) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "today \(time)" }
        if calendar.isDateInTomorrow(date) { return "tomorrow \(time)" }
        return date.formatted(.dateTime.weekday(.abbreviated)) + " " + time
    }

    private func bar(_ value: Double, height: CGFloat = 8) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.08))
                Capsule()
                    .fill(value >= target ? Color.brand : Color.brand.opacity(0.5))
                    .frame(width: geo.size.width * min(1, value / target))
            }
        }
        .frame(height: height)
    }
}
