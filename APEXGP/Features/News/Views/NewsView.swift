import SwiftUI

@MainActor
struct NewsView: View {
    @State private var viewModel: NewsViewModel
    let onBack: () -> Void

    init(
        viewModel: NewsViewModel,
        initialArticle: NewsArticle? = nil,
        onBack: @escaping () -> Void
    ) {
        if let initialArticle {
            viewModel.selectedArticle = initialArticle
        }
        self._viewModel = State(initialValue: viewModel)
        self.onBack = onBack
    }

    var body: some View {
        ZStack {
            Backdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if viewModel.isSearchVisible {
                        CapsuleSearchField(prompt: "Search news, teams, drivers...", text: $viewModel.searchQuery)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    categoryStrip
                    content
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .refreshable { await viewModel.refresh() }
        }
        .task { await viewModel.loadIfNeeded() }
        .sheet(item: $viewModel.selectedArticle) { article in
            NewsDetailSheet(article: article)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(F1.background)
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.articles.isEmpty && viewModel.isLoading {
            statusCard(
                icon: "arrow.triangle.2.circlepath",
                title: "Loading F1 news",
                message: "Finding the latest stories from the paddock.",
                showsProgress: true
            )
        } else if viewModel.articles.isEmpty, let errorMessage = viewModel.errorMessage {
            errorCard(errorMessage)
        } else if viewModel.articles.isEmpty {
            statusCard(
                icon: "newspaper",
                title: "No F1 news yet",
                message: "Pull down to check for the latest stories."
            )
        } else if viewModel.filteredArticles.isEmpty {
            statusCard(
                icon: "magnifyingglass",
                title: "No matching articles",
                message: "Try another category or clear your search."
            )
        } else {
            if let errorMessage = viewModel.errorMessage {
                inlineError(errorMessage)
            }

            if let featured = viewModel.featuredArticle {
                NewsCardView(article: featured, isFeatured: true) {
                    viewModel.selectedArticle = featured
                }
            }

            LazyVStack(spacing: 10) {
                ForEach(viewModel.listArticles) { article in
                    NewsCardView(article: article) {
                        viewModel.selectedArticle = article
                    }
                }
            }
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
            Text("LIVE FROM THE PADDOCK")
                .font(.system(size: 10, weight: .bold))
                .tracking(2)
                .foregroundStyle(F1.red)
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
                            .background(Capsule().fill(isSelected ? F1.red : F1.surface))
                            .overlay(Capsule().stroke(isSelected ? F1.red : .white.opacity(0.12), lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func statusCard(
        icon: String,
        title: String,
        message: String,
        showsProgress: Bool = false
    ) -> some View {
        VStack(spacing: 9) {
            if showsProgress {
                ProgressView()
                    .tint(F1.red)
                    .padding(.bottom, 4)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(F1.muted)
            }
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
            if !showsProgress, viewModel.errorMessage != nil {
                Button("Retry") {
                    Task { await viewModel.refresh() }
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(F1.red, in: Capsule())
                .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
        .padding(.horizontal, 20)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 27, weight: .semibold))
                .foregroundStyle(F1.red)
            Text("Couldn’t load live news")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
            Button {
                Task { await viewModel.refresh() }
            } label: {
                Label("Try Again", systemImage: "arrow.clockwise")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(F1.red, in: Capsule())
            }
            .padding(.top, 3)
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private func inlineError(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(F1.yellow)
            Text(message)
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(2)
            Spacer(minLength: 0)
            Button {
                Task { await viewModel.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .foregroundStyle(.white)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .padding(12)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct NewsDetailSheet: View {
    let article: NewsArticle

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                NewsArticleImage(article: article)
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                HStack(spacing: 8) {
                    Text(article.sourceName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(F1.red, in: Capsule())
                    Text(article.relativePublishedLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Text(article.title)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)

                if let summary = article.summary {
                    Text(summary)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineSpacing(5)
                }

                if let url = article.articleURL {
                    Link(destination: url) {
                        Label("Read full story", systemImage: "arrow.up.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(F1.redGradient, in: Capsule())
                    }
                }
            }
            .padding(20)
        }
    }
}
