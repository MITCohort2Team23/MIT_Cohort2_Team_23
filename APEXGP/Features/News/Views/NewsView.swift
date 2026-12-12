<<<<<<< HEAD
import SwiftUI

struct NewsSeeAllPayload: Identifiable {
    let id = UUID()
    let title: String
    let items: [NewsItem]
}

struct NewsView: View {
    @State private var viewModel: NewsViewModel
    @AppStorage("favouriteDriverIDs") private var favouriteDriverIDsRaw = "LEC,VER,NOR,HAM"
    @State private var seeAllPayload: NewsSeeAllPayload?
    let onBack: () -> Void

    init(initialArticle: NewsItem? = nil, onBack: @escaping () -> Void) {
        self._viewModel = State(initialValue: NewsViewModel(initialArticle: initialArticle))
        self.onBack = onBack
    }

    var body: some View {
        ZStack {
            Backdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                        .padding(.horizontal, 18)

                    NewsSectionView(
                        title: "LATEST NEWS",
                        items: viewModel.latestSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Latest News", items: viewModel.latestSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: viewModel.driverSectionTitle(from: favouriteDriverIDsRaw).uppercased(),
                        items: viewModel.driverSectionItems(from: favouriteDriverIDsRaw),
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(
                                title: viewModel.driverSectionTitle(from: favouriteDriverIDsRaw),
                                items: viewModel.driverSectionItems(from: favouriteDriverIDsRaw)
                            )
                        }
                    )

                    NewsSectionView(
                        title: "RACE WEEKEND HUB",
                        items: viewModel.raceWeekendSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Race Weekend Hub", items: viewModel.raceWeekendSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "TECH & AERO",
                        items: viewModel.techAeroSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Tech & Aero", items: viewModel.techAeroSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "PADDOCK QUOTES",
                        items: viewModel.paddockQuotesSectionItems,
                        isQuoteSection: true,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Paddock Quotes", items: viewModel.paddockQuotesSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "TEAM & CHAMPIONSHIP WATCH",
                        items: viewModel.championshipSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Team & Championship Watch", items: viewModel.championshipSectionItems)
                        }
                    )
                }
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .fullScreenCover(item: $seeAllPayload) { payload in
            FilteredNewsListView(title: payload.title, items: payload.items) { article in
                seeAllPayload = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    viewModel.selectedArticle = article
                }
            }
        }
        .sheet(item: $viewModel.selectedArticle) { article in
            NewsDetailSheet(item: article)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(F1.background)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HButton(feedback: .impact(weight: .light), action: onBack) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Home")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)

                Spacer()

                HButton(feedback: .selection) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        viewModel.isSearchVisible.toggle()
                        if !viewModel.isSearchVisible {
                            viewModel.searchQuery = ""
                        }
                    }
                } label: {
                    Image(systemName: viewModel.isSearchVisible ? "xmark" : "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(F1.surface.opacity(0.8), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Text("NEWS")
                .font(.system(size: 32, weight: .black))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Category Filters

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NewsCategory.allCases) { category in
                    let isSelected = viewModel.selectedCategory == category
                    HButton(feedback: .selection) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            viewModel.selectedCategory = category
                        }
                    } label: {
                        Text(category.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.75))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? F1.red : F1.surface)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? F1.red : .white.opacity(0.12), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Featured Card

    private func featuredCard(_ item: NewsItem) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            viewModel.selectedArticle = item
        } label: {
            ZStack(alignment: .bottomLeading) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(height: 196)
                    .frame(maxWidth: .infinity)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.45), .black.opacity(0.92)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        categoryBadge(text: item.source, color: item.color)
                        Text("\(item.age) · Sample")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                    }

                    HStack(alignment: .bottom) {
                        Text(item.title)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(14)
            }
            .frame(height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: - Horizontal Compact News Card

    private func newsListCard(_ item: NewsItem) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            viewModel.selectedArticle = item
        } label: {
            HStack(spacing: 12) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(width: 78, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        categoryBadge(text: item.source, color: item.color)
                        Text("\(item.age) · Sample")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }

                    Text(item.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .padding(11)
            .flowCard(radius: 16)
        }
        .buttonStyle(PressStyle())
    }

    private func categoryBadge(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: Capsule())
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "newspaper")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(F1.muted)
            Text("No matching articles")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
            Text("Try another category or clear your search filter.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .flowCard(radius: 18)
    }
}

struct NewsThumb: View {
    let asset: String
    let icon: String
    let color: Color

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [color.opacity(0.9), color.opacity(0.25), F1.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
            Image(asset)
                .resizable()
                .scaledToFill()
        }
        .clipped()
    }
}

private struct NewsDetailSheet: View {
    let item: NewsItem

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                HStack(spacing: 8) {
                    Text(item.source)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(item.color, in: Capsule())

                    Text("\(item.age) · Sample Article")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Text(item.title)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)

                Text(item.summary)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineSpacing(5)
            }
            .padding(20)
        }
    }
}
=======
import SwiftUI

struct NewsSeeAllPayload: Identifiable {
    let id = UUID()
    let title: String
    let items: [NewsItem]
}

struct NewsView: View {
    @State private var viewModel: NewsViewModel
    @AppStorage("favouriteDriverIDs") private var favouriteDriverIDsRaw = "LEC,VER,NOR,HAM"
    @State private var seeAllPayload: NewsSeeAllPayload?
    let onBack: () -> Void

    init(initialArticle: NewsItem? = nil, onBack: @escaping () -> Void) {
        self._viewModel = State(initialValue: NewsViewModel(initialArticle: initialArticle))
        self.onBack = onBack
    }

    var body: some View {
        ZStack {
            Backdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                        .padding(.horizontal, 18)

                    NewsSectionView(
                        title: "LATEST NEWS",
                        items: viewModel.latestSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Latest News", items: viewModel.latestSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: viewModel.driverSectionTitle(from: favouriteDriverIDsRaw).uppercased(),
                        items: viewModel.driverSectionItems(from: favouriteDriverIDsRaw),
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(
                                title: viewModel.driverSectionTitle(from: favouriteDriverIDsRaw),
                                items: viewModel.driverSectionItems(from: favouriteDriverIDsRaw)
                            )
                        }
                    )

                    NewsSectionView(
                        title: "RACE WEEKEND HUB",
                        items: viewModel.raceWeekendSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Race Weekend Hub", items: viewModel.raceWeekendSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "TECH & AERO",
                        items: viewModel.techAeroSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Tech & Aero", items: viewModel.techAeroSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "PADDOCK QUOTES",
                        items: viewModel.paddockQuotesSectionItems,
                        isQuoteSection: true,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Paddock Quotes", items: viewModel.paddockQuotesSectionItems)
                        }
                    )

                    NewsSectionView(
                        title: "TEAM & CHAMPIONSHIP WATCH",
                        items: viewModel.championshipSectionItems,
                        onSelect: { viewModel.selectedArticle = $0 },
                        onSeeAll: {
                            seeAllPayload = NewsSeeAllPayload(title: "Team & Championship Watch", items: viewModel.championshipSectionItems)
                        }
                    )
                }
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .fullScreenCover(item: $seeAllPayload) { payload in
            FilteredNewsListView(title: payload.title, items: payload.items) { article in
                seeAllPayload = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    viewModel.selectedArticle = article
                }
            }
        }
        .sheet(item: $viewModel.selectedArticle) { article in
            NewsDetailSheet(item: article)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(F1.background)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HButton(feedback: .impact(weight: .light), action: onBack) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Home")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                }
                .buttonStyle(.plain)

                Spacer()

                HButton(feedback: .selection) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        viewModel.isSearchVisible.toggle()
                        if !viewModel.isSearchVisible {
                            viewModel.searchQuery = ""
                        }
                    }
                } label: {
                    Image(systemName: viewModel.isSearchVisible ? "xmark" : "magnifyingglass")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(F1.surface.opacity(0.8), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Text("NEWS")
                .font(.system(size: 32, weight: .black))
                .foregroundStyle(.white)
        }
    }

    // MARK: - Category Filters

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NewsCategory.allCases) { category in
                    let isSelected = viewModel.selectedCategory == category
                    HButton(feedback: .selection) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            viewModel.selectedCategory = category
                        }
                    } label: {
                        Text(category.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.75))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(isSelected ? F1.red : F1.surface)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? F1.red : .white.opacity(0.12), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Featured Card

    private func featuredCard(_ item: NewsItem) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            viewModel.selectedArticle = item
        } label: {
            ZStack(alignment: .bottomLeading) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(height: 196)
                    .frame(maxWidth: .infinity)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.45), .black.opacity(0.92)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        categoryBadge(text: item.source, color: item.color)
                        Text("\(item.age) · Sample")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                    }

                    HStack(alignment: .bottom) {
                        Text(item.title)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(14)
            }
            .frame(height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: - Horizontal Compact News Card

    private func newsListCard(_ item: NewsItem) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            viewModel.selectedArticle = item
        } label: {
            HStack(spacing: 12) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(width: 78, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        categoryBadge(text: item.source, color: item.color)
                        Text("\(item.age) · Sample")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }

                    Text(item.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .padding(11)
            .flowCard(radius: 16)
        }
        .buttonStyle(PressStyle())
    }

    private func categoryBadge(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: Capsule())
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "newspaper")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(F1.muted)
            Text("No matching articles")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
            Text("Try another category or clear your search filter.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .flowCard(radius: 18)
    }
}

struct NewsThumb: View {
    let asset: String
    let icon: String
    let color: Color

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [color.opacity(0.9), color.opacity(0.25), F1.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
            Image(asset)
                .resizable()
                .scaledToFill()
        }
        .clipped()
    }
}

private struct NewsDetailSheet: View {
    let item: NewsItem

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                HStack(spacing: 8) {
                    Text(item.source)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(item.color, in: Capsule())

                    Text("\(item.age) · Sample Article")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Text(item.title)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)

                Text(item.summary)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineSpacing(5)
            }
            .padding(20)
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
