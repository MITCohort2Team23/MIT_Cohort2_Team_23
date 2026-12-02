import SwiftUI

struct NewsCardView: View {
    let article: NewsArticle
    var isFeatured = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                NewsArticleImage(article: article)
                    .frame(height: isFeatured ? 190 : 106)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 7) {
                        Text(article.sourceName)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(F1.muted)

                    Text(article.title)
                        .font(.system(size: isFeatured ? 18 : 14, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .lineLimit(isFeatured ? 3 : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(article.relativePublishedLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if isFeatured, let summary = article.summary {
                        Text(summary)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(13)
            }
            .background(F1.surface.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(.white.opacity(0.1), lineWidth: 1)
            }
        }
        .buttonStyle(PressStyle())
    }
}

struct NewsArticleImage: View {
    let article: NewsArticle

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [F1.red.opacity(0.3), F1.surface, F1.background],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let imageURL = article.imageURL {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else if phase.error != nil {
                        placeholder
                    } else {
                        ProgressView()
                            .tint(.white.opacity(0.7))
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var placeholder: some View {
        Image(systemName: "newspaper")
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(.white.opacity(0.8))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
