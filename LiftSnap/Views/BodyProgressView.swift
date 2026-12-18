import SwiftUI
import SwiftData

/// This week's training on a rotating body, with sets per muscle.
struct BodyProgressView: View {
    @Query(sort: \SetRecord.date, order: .reverse) private var sets: [SetRecord]
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner
    var compact = false

    private var target: Double {
        Double(Prescription.make(goal: goal, experience: experience).weeklySetsPerMuscle ?? 10)
    }

    private var volume: [MuscleGroup: Double] { CoachAdapter.weeklyVolume(sets) }

    private var trainedGroups: Int { volume.keys.filter { $0 != .other }.count }

    var body: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottom) {
                RadialGradient(colors: [Color.brand.opacity(0.16), .clear], center: .center, startRadius: 10, endRadius: 220)
                BodyFigureView(intensity: volume.mapValues { min(1, $0 / target) })
                    .frame(height: compact ? 260 : 380)
                Text("Drag to turn")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 4)
            }
            .frame(height: compact ? 260 : 380)
            .accessibilityElement()
            .accessibilityLabel("Body showing muscles trained in the last 7 days")

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last 7 days").font(.headline)
                    Text("\(trainedGroups) of 8 muscle groups trained · target \(Int(target)) sets each")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            VStack(spacing: 10) {
                ForEach(MuscleGroup.allCases.filter { $0 != .other }) { group in
                    let value = volume[group] ?? 0
                    HStack(spacing: 10) {
                        Image(systemName: group.symbol)
                            .frame(width: 22)
                            .foregroundStyle(value > 0 ? Color.brand : .secondary)
                        Text(group.displayName).font(.subheadline).frame(width: 76, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.08))
                                Capsule()
                                    .fill(value >= target ? Color.brand : Color.brand.opacity(0.5))
                                    .frame(width: geo.size.width * min(1, value / target))
                            }
                        }
                        .frame(height: 8)
                        Text(SetCoach.setCount(value))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(value >= target ? Color.brand : .primary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }
            }
            if !compact {
                Text("Sets where a muscle helps (like triceps on a chest press) count as half a set.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
