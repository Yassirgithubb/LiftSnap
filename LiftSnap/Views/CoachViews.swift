import SwiftUI

/// The card shown after a set: next weight, reps, effort, rest timer and the reasons.
struct SuggestionCard: View {
    let suggestion: CoachSuggestion
    let setDate: Date
    var onAddRIR: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: suggestion.action == .exerciseDone ? "checkmark.seal.fill" : icon)
                    .foregroundStyle(.tint)
                Text(suggestion.headline)
                    .font(.title3.bold())
            }
            Text(suggestion.detail)
                .font(.subheadline)

            if suggestion.action == .nextSet {
                restTimer
            }

            if let note = suggestion.volumeNote {
                Label(note, systemImage: "chart.bar.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if suggestion.needsRIR, let onAddRIR {
                Button("Add how many reps you had left", action: onAddRIR)
                    .font(.subheadline)
            }

            DisclosureGroup("Why") {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(suggestion.reasons) { reason in
                        ReasonRow(reason: reason)
                    }
                    NavigationLink("All the research") { EvidenceView() }
                        .font(.footnote)
                }
                .padding(.top, 6)
            }
            .font(.subheadline)
        }
        .padding(.vertical, 4)
    }

    private var icon: String {
        if suggestion.weightChange > 0 { return "arrow.up.circle.fill" }
        if suggestion.weightChange < 0 { return "arrow.down.circle.fill" }
        return "equal.circle.fill"
    }

    @ViewBuilder
    private var restTimer: some View {
        let lo = setDate.addingTimeInterval(TimeInterval(suggestion.restSeconds.lowerBound))
        let hi = setDate.addingTimeInterval(TimeInterval(suggestion.restSeconds.upperBound))
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 6) {
                Image(systemName: "timer")
                if context.date < lo {
                    Text("Rest ") + Text(timerInterval: context.date...lo, countsDown: true) + Text(" more")
                } else if context.date < hi {
                    Text("Ready when you are")
                } else {
                    Text("Rested")
                }
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(context.date < lo ? Color.orange : Color.green)
        }
    }
}

struct ReasonRow: View {
    let reason: CoachReason

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(reason.text)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Text(reason.evidence.label)
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(color.opacity(0.15), in: Capsule())
                    .foregroundStyle(color)
                Text(reason.sources.joined(separator: ", "))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var color: Color {
        switch reason.evidence {
        case .strong: .green
        case .moderate: .blue
        case .limited: .orange
        }
    }
}

/// Segmented picker for reps in reserve (0, 1, 2, 3, 4, 5+).
struct RIRPicker: View {
    @Binding var rir: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Reps left in the tank")
            Picker("Reps left in the tank", selection: $rir) {
                ForEach(0...5, id: \.self) { value in
                    Text(value == 5 ? "5+" : "\(value)").tag(Optional(value))
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

struct EvidenceView: View {
    var body: some View {
        List {
            Section {
                Text("LiftSnap's suggestions use systematic reviews and meta-analyses: studies that pool many trials and many people. Each suggestion is labelled with how strong its evidence is.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(EvidenceSource.all) { source in
                Section(source.tag) {
                    Text(source.finding)
                    Label(source.size, systemImage: "person.3.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(source.citation)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let url = source.url.flatMap(URL.init(string:)) {
                        Link("Open", destination: url).font(.caption)
                    }
                }
            }
        }
        .navigationTitle("The research")
    }
}

/// Goal and experience picker, shown on first launch and from Settings.
struct OnboardingView: View {
    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner
    @AppStorage(AppSettings.onboardedKey) private var onboarded = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(TrainingGoal.allCases) { option in
                        Button {
                            goal = option
                        } label: {
                            HStack {
                                Image(systemName: option.symbol).frame(width: 28)
                                VStack(alignment: .leading) {
                                    Text(option.title).font(.headline)
                                    Text(option.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if goal == option { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                } header: {
                    Text("What's your main goal?")
                }

                Section {
                    Picker("Experience", selection: $experience) {
                        ForEach(ExperienceLevel.allCases) { level in
                            VStack(alignment: .leading) {
                                Text(level.title)
                                Text(level.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            .tag(level)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("How long have you been lifting?")
                }

                Section {
                    PrescriptionSummary(prescription: Prescription.make(goal: goal, experience: experience))
                } header: {
                    Text("Your targets")
                } footer: {
                    Text("Based on meta-analyses and the 2026 ACSM position stand. You can change this any time in Settings.")
                }
            }
            .navigationTitle("Your training")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onboarded = true
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}

struct PrescriptionSummary: View {
    let prescription: Prescription

    var body: some View {
        let p = prescription
        VStack(alignment: .leading, spacing: 6) {
            row("Reps per set", "\(p.repRange.lowerBound)–\(p.repRange.upperBound)")
            row("Reps left in the tank", SetCoach.rirText(p.rirRange).replacingOccurrences(of: " reps", with: ""))
            row("Sets per exercise", "\(p.setsPerExercise)")
            row("Rest", "\(duration(p.restSeconds.lowerBound))–\(duration(p.restSeconds.upperBound))")
            if let weekly = p.weeklySetsPerMuscle {
                row("Sets per muscle per week", "\(weekly)+")
            }
            row("Train each muscle", "\(p.sessionsPerMusclePerWeek)+ times a week")
        }
        .font(.subheadline)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold()
        }
    }

    private func duration(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds) s" }
        let m = Double(seconds) / 60
        return m.formatted(.number.precision(.fractionLength(0...1))) + " min"
    }
}
