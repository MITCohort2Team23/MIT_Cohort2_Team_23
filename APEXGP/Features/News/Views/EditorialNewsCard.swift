<<<<<<< HEAD
import SwiftUI

struct EditorialNewsCard: View {
    let item: NewsItem
    var isQuote: Bool = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [item.color.opacity(0.28), F1.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(item.category.rawValue.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(item.color.opacity(0.45), in: Capsule())

                    Spacer()

                    Text(item.age)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 8)

                if isQuote {
                    Text("“\(item.title)”")
                        .font(.system(size: 14, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    if let speaker = item.speaker {
                        Text("— \(speaker) · \(item.source)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                } else {
                    Text(item.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(14)
        }
        .frame(height: 165)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(item.color.opacity(0.35), lineWidth: 1)
        )
    }
}
=======
import SwiftUI

struct EditorialNewsCard: View {
    let item: NewsItem
    var isQuote: Bool = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [item.color.opacity(0.28), F1.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(item.category.rawValue.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(item.color.opacity(0.45), in: Capsule())

                    Spacer()

                    Text(item.age)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 8)

                if isQuote {
                    Text("“\(item.title)”")
                        .font(.system(size: 14, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    if let speaker = item.speaker {
                        Text("— \(speaker) · \(item.source)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                            .padding(.top, 4)
                    }
                } else {
                    Text(item.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(14)
        }
        .frame(height: 165)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(item.color.opacity(0.35), lineWidth: 1)
        )
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
