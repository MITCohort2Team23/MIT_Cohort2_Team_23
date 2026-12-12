<<<<<<< HEAD
import SwiftUI

struct NewsSectionView: View {
    let title: String
    let items: [NewsItem]
    var isQuoteSection: Bool = false
    let onSelect: (NewsItem) -> Void
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title)
                Spacer()
                Button(action: onSeeAll) {
                    HStack(spacing: 4) {
                        Text("See All")
                            .font(.system(size: 12, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(F1.red)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)

            if items.isEmpty {
                Text("No articles available in this section yet.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flowCard(radius: 16)
                    .padding(.horizontal, 18)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { item in
                            HButton(feedback: .selection) {
                                onSelect(item)
                            } label: {
                                EditorialNewsCard(item: item, isQuote: isQuoteSection)
                                    .containerRelativeFrame(.horizontal) { length, _ in
                                        max(length - 36, 200)
                                    }
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 18)
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}
=======
import SwiftUI

struct NewsSectionView: View {
    let title: String
    let items: [NewsItem]
    var isQuoteSection: Bool = false
    let onSelect: (NewsItem) -> Void
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title)
                Spacer()
                Button(action: onSeeAll) {
                    HStack(spacing: 4) {
                        Text("See All")
                            .font(.system(size: 12, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(F1.red)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)

            if items.isEmpty {
                Text("No articles available in this section yet.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flowCard(radius: 16)
                    .padding(.horizontal, 18)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { item in
                            HButton(feedback: .selection) {
                                onSelect(item)
                            } label: {
                                EditorialNewsCard(item: item, isQuote: isQuoteSection)
                                    .containerRelativeFrame(.horizontal) { length, _ in
                                        max(length - 36, 200)
                                    }
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 18)
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
