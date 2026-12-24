import SwiftUI

/// A month grid. Days you trained are marked in teal; tap a day to select it.
struct MonthCalendar: View {
    @Binding var month: Date
    @Binding var selected: Date
    /// Start of day → number of sessions that day.
    let sessionsPerDay: [Date: Int]
    /// What is counted, singular: "session" or "meal".
    var noun = "session"

    private var calendar: Calendar { Calendar.current }

    private var monthStart: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
    }

    /// Leading blanks, then each day of the month.
    private var cells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let weekday = calendar.component(.weekday, from: monthStart)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7
        let days = range.compactMap { day -> Date? in
            calendar.date(byAdding: .day, value: day - 1, to: monthStart)
        }
        return Array(repeating: nil, count: blanks) + days
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private var sessionsThisMonth: Int {
        sessionsPerDay.filter { calendar.isDate($0.key, equalTo: monthStart, toGranularity: .month) }
            .values.reduce(0, +)
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Previous month")
                Spacer()
                VStack(spacing: 2) {
                    Text(monthStart, format: .dateTime.month(.wide).year())
                        .font(.headline)
                    Text("\(sessionsThisMonth) \(noun)\(sessionsThisMonth == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
                    .accessibilityLabel("Next month")
            }
            .buttonStyle(.borderless)
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.brand)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date)
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }
        }
        .padding(.vertical, 8)
        .gesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                if value.translation.width < -40 { shiftMonth(1) }
                if value.translation.width > 40 { shiftMonth(-1) }
            }
        )
    }

    private func dayCell(_ date: Date) -> some View {
        let day = calendar.startOfDay(for: date)
        let count = sessionsPerDay[day] ?? 0
        let isSelected = calendar.isDate(date, inSameDayAs: selected)
        let isToday = calendar.isDateInToday(date)
        return Button {
            selected = day
        } label: {
            VStack(spacing: 3) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.callout.weight(isToday || count > 0 ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(isSelected ? Color.brandInk : (isToday ? Color.brand : Color.primary))
                    .frame(width: 34, height: 34)
                    .background {
                        if isSelected {
                            Circle().fill(Color.brand)
                        } else if count > 0 {
                            Circle().fill(Color.brand.opacity(0.18))
                        }
                    }
                HStack(spacing: 2) {
                    ForEach(0..<min(count, 3), id: \.self) { _ in
                        Circle().fill(Color.brand).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
            + Text(count > 0 ? ", \(count) \(noun)\(count == 1 ? "" : "s")" : ""))
    }

    private func shiftMonth(_ delta: Int) {
        withAnimation(.snappy) {
            month = calendar.date(byAdding: .month, value: delta, to: monthStart) ?? month
        }
    }
}
