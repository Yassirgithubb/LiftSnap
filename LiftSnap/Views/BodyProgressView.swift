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
        let trained = MuscleGroup.allCases.filter { $0 != .other && (volume[$0] ?? 0) > 0 }.count

        VStack(spacing: 16) {
            ZStack(alignment: .bottom) {
                RadialGradient(colors: [Color.brand.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 240)
                BodyFigureView(intensity: regions.mapValues { min(1, $0 / target) }, style: style)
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
                    Text("Last 7 days").font(.headline)
                    Text("\(trained) of 8 muscle groups trained · goal \(Int(target)) sets each")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(spacing: 12) {
                ForEach(MuscleGroup.allCases.filter { $0 != .other }) { group in
                    groupRow(group, value: volume[group] ?? 0, regions: regions)
                }
            }

            if !compact {
                Text("Each exercise counts for the muscle parts that trials show it grows: 1 set where it's a main target, ½ where it measurably helps, 0 where it barely grows. A drop set counts as part of the set before it. Tap a muscle for its parts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func groupRow(_ group: MuscleGroup, value: Double, regions: [MuscleRegion: Double]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.snappy) { expanded = expanded == group ? nil : group }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: group.symbol)
                        .frame(width: 22)
                        .foregroundStyle(value > 0 ? Color.brand : .secondary)
                    Text(group.displayName).font(.subheadline).frame(width: 76, alignment: .leading)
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
