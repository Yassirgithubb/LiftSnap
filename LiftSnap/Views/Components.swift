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
