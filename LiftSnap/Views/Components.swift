import SwiftUI

/// Big value with faint − and + on either side (30 % opacity). Hold to repeat.
struct ValueStepper: View {
    let title: String
    @Binding var value: Double
    var step: Double = 1
    var range: ClosedRange<Double> = 0...2000
    var unit: String? = nil
    var editable = false
    var highlight = false

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .foregroundStyle(highlight ? Color.orange : Color.primary)
            Spacer(minLength: 8)
            stepButton("minus") { value = max(range.lowerBound, value - step) }
            Group {
                if editable {
                    TextField("0", value: $value, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                } else {
                    Text(value.weightString)
                        .contentTransition(.numericText(value: value))
                        .animation(.snappy, value: value)
                }
            }
            .font(.title2.bold().monospacedDigit())
            .frame(minWidth: 64)
            stepButton("plus") { value = min(range.upperBound, value + step) }
            if let unit {
                Text(unit).font(.subheadline).foregroundStyle(.secondary).frame(width: 22, alignment: .leading)
            }
        }
        .padding(.vertical, 2)
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .frame(width: 40, height: 40)
                .foregroundStyle(Color.primary)
                .background(Circle().fill(Color.white.opacity(0.12)))
                .opacity(0.3)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityLabel(symbol == "plus" ? "Increase \(title)" : "Decrease \(title)")
    }
}

extension Binding where Value == Int {
    /// Lets an Int field drive a `ValueStepper`.
    var asDouble: Binding<Double> {
        Binding<Double>(get: { Double(wrappedValue) }, set: { wrappedValue = Int($0.rounded()) })
    }
}

/// A tappable capsule, filled teal when selected.
struct Chip: View {
    let title: String
    var systemImage: String? = nil
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage).font(.caption) }
                Text(title).font(.subheadline.weight(.medium)).lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? Color.brandInk : Color.primary)
            .background(selected ? AnyShapeStyle(Color.brand) : AnyShapeStyle(Color.white.opacity(0.1)), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Lays chips out in rows, wrapping to the next line.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// "Mid chest 100 % · Upper chest 51 % …": how much one set of a movement counts for each part.
struct CreditChips: View {
    let credits: [MuscleRegion: Double]

    var body: some View {
        let ordered = MuscleRegion.allCases.filter { (credits[$0] ?? 0) > 0 }
            .sorted { (credits[$0] ?? 0) > (credits[$1] ?? 0) }
        FlowLayout(spacing: 6) {
            ForEach(ordered) { region in
                let full = (credits[region] ?? 0) >= 1
                Text("\(region.displayName) \(Int(((credits[region] ?? 0) * 100).rounded())) %")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(full ? Color.brandInk : Color.brand)
                    .background(full ? Color.brand : Color.brand.opacity(0.15), in: Capsule())
            }
        }
    }
}

/// Pick the movement; shows which muscle parts each set counts for and why.
struct MovementPicker: View {
    @Binding var selection: MovementPattern?
    var fallback: MuscleGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Movement", selection: $selection) {
                Text("Not sure").tag(MovementPattern?.none)
                ForEach(MovementPattern.allCases) { pattern in
                    Text(pattern.displayName).tag(Optional(pattern))
                }
            }
            .pickerStyle(.menu)
            Text("Each set counts for").font(.caption).foregroundStyle(.secondary)
            CreditChips(credits: MuscleCredit.credits(pattern: selection, group: fallback))
            if let selection {
                Text(selection.credit.note
                     + (selection.credit.sources.isEmpty ? "" : " (" + selection.credit.sources.joined(separator: ", ") + ")"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Pick the movement so sets count for the right muscle parts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

/// "Last time · Thu 18 Dec: 50×10, 50×9, 45×12 · go up to 52.5 kg [Use]".
struct LastTimeSection: View {
    let lastTime: CoachAdapter.LastTime
    var twoSided = false
    let onUse: () -> Void

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 6) {
                    ForEach(lastTime.sets) { set in
                        Text(set.isDropSet ? "↳ \(set.weight.weightString)×\(set.reps ?? 0)" : "\(set.weight.weightString)×\(set.reps ?? 0)")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.primary.opacity(set.isDropSet ? 0.04 : 0.08), in: Capsule())
                    }
                }
                Label(lastTime.advice, systemImage: "sparkles")
                    .font(.callout)
                    .labelStyle(TintedIconLabelStyle())
                if let start = lastTime.startWeight {
                    Button(action: onUse) {
                        Text("Use \(start.weightString) \(lastTime.unit.rawValue)" + (twoSided ? " (\((start / 2).weightString) a side)" : ""))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(BrandButtonStyle())
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Last time · \(lastTime.date.formatted(.dateTime.weekday(.wide).day().month())) · \(lastTime.workingSets) set\(lastTime.workingSets == 1 ? "" : "s")")
        }
    }
}
