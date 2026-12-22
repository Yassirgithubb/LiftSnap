import SwiftUI

/// The card shown after a set: what to do next in one line, the key numbers as chips,
/// one plain sentence on why, and the research one tap away.
struct SuggestionCard: View {
    let suggestion: CoachSuggestion
    let setDate: Date
    var onAddRIR: (() -> Void)?
    @State private var showResearch = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: suggestion.action == .exerciseDone ? "checkmark.seal.fill" : icon)
                    .foregroundStyle(.tint)
                Text(suggestion.headline)
                    .font(.title3.bold())
            }

            if suggestion.action == .exerciseDone {
                Text(suggestion.detail).font(.subheadline)
            }

            FlowLayout(spacing: 6) {
                if suggestion.action == .nextSet { restChip }
                InfoChip(systemImage: "repeat", text: "\(suggestion.repRange.lowerBound)–\(suggestion.repRange.upperBound) reps")
                InfoChip(systemImage: "gauge.with.dots.needle.67percent", text: "\(SetCoach.rirText(suggestion.rirRange)) left")
            }

            if !suggestion.why.isEmpty {
                Label(suggestion.why, systemImage: "lightbulb.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .labelStyle(TintedIconLabelStyle())
            }

            if let note = suggestion.volumeNote {
                Label(note, systemImage: "chart.bar.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .labelStyle(TintedIconLabelStyle())
            }

            if suggestion.needsRIR, let onAddRIR {
                Button("Add how many reps you had left", action: onAddRIR)
                    .font(.subheadline)
            }

            DisclosureGroup(isExpanded: $showResearch) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(suggestion.reasons) { reason in
                        ReasonRow(reason: reason)
                    }
                    NavigationLink("All the studies") { EvidenceView() }
                        .font(.footnote)
                }
                .padding(.top, 8)
            } label: {
                Text("Why, in research terms").font(.subheadline)
            }
        }
        .padding(.vertical, 4)
    }

    private var icon: String {
        if suggestion.weightChange > 0 { return "arrow.up.circle.fill" }
        if suggestion.weightChange < 0 { return "arrow.down.circle.fill" }
        return "equal.circle.fill"
    }

    private var restChip: some View {
        let lo = setDate.addingTimeInterval(TimeInterval(suggestion.restSeconds.lowerBound))
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            if context.date < lo {
                InfoChip(systemImage: "timer", text: "Rest " + Duration.seconds(lo.timeIntervalSince(context.date).rounded(.up)).formatted(.time(pattern: .minuteSecond)),
                         color: .orange)
            } else {
                InfoChip(systemImage: "checkmark", text: "Rested, go", color: .green)
            }
        }
    }
}

/// Small rounded chip with an icon: "8–12 reps", "Rest 1:20".
struct InfoChip: View {
    let systemImage: String
    let text: String
    var color: Color = .primary

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.footnote.weight(.semibold).monospacedDigit())
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.08), in: Capsule())
    }
}

struct TintedIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon.foregroundStyle(.tint)
            configuration.title
        }
    }
}

/// One reason: the plain version first; tap for the detail and the studies.
struct ReasonRow: View {
    let reason: CoachReason
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation(.snappy) { expanded.toggle() }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Text(reason.headline)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 4) {
                    if reason.text != reason.headline {
                        Text(reason.text).font(.footnote).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(reason.evidence.label + (reason.sources.isEmpty ? "" : " · " + reason.sources.joined(separator: ", ")))
                        .font(.caption2)
                        .foregroundStyle(color)
                }
                .padding(.leading, 16)
                .transition(.opacity)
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
