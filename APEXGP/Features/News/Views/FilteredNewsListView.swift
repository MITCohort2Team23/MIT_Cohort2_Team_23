<<<<<<< HEAD
import SwiftUI

struct FilteredNewsListView: View {
    let title: String
    let items: [NewsItem]
    let onSelect: (NewsItem) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        HButton(feedback: .impact(weight: .light)) {
                            dismiss()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("News")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(F1.red)
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }

                    Text(title.uppercased())
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(.white)

                    if items.isEmpty {
                        Text("No articles found for \(title).")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .flowCard(radius: 16)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(items) { item in
                                HButton(feedback: .selection) {
                                    onSelect(item)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: item.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(item.color)
                                            .frame(width: 36, height: 36)
                                            .background(item.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text("\(item.source.uppercased()) · \(item.age)")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(F1.muted)
                                            Text(item.title)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(F1.muted)
                                    }
                                    .padding(12)
                                    .flowCard(radius: 16)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }
}
=======
import SwiftUI

struct FilteredNewsListView: View {
    let title: String
    let items: [NewsItem]
    let onSelect: (NewsItem) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        HButton(feedback: .impact(weight: .light)) {
                            dismiss()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("News")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(F1.red)
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }

                    Text(title.uppercased())
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(.white)

                    if items.isEmpty {
                        Text("No articles found for \(title).")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .flowCard(radius: 16)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(items) { item in
                                HButton(feedback: .selection) {
                                    onSelect(item)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: item.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(item.color)
                                            .frame(width: 36, height: 36)
                                            .background(item.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text("\(item.source.uppercased()) · \(item.age)")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(F1.muted)
                                            Text(item.title)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(F1.muted)
                                    }
                                    .padding(12)
                                    .flowCard(radius: 16)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
