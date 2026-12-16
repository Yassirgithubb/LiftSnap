import SwiftUI

struct SetRow: View {
    let set: SetRecord
    var isBest = false

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 2) {
                Text(set.exercise?.name ?? "Unknown exercise")
                    .font(.headline)
                    .lineLimit(1)
                Text(set.date, format: .dateTime.hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    if isBest {
                        Image(systemName: "trophy.fill").foregroundStyle(.yellow)
                    }
                    Text(set.weightText)
                        .font(.headline.monospacedDigit())
                }
                if let reps = set.reps {
                    Text("× \(reps) reps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let data = set.photo, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Image(systemName: set.exercise?.muscleGroup.symbol ?? "dumbbell")
                .frame(width: 44, height: 44)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}
