import SwiftUI

// MARK: - 0. APP + CUSTOM TAB BAR

@main
struct F1CompanionApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .preferredColorScheme(.dark)
        }
    }
}

enum AppTab: CaseIterable {
    case home, telemetry, tryon, standings

    var title: String {
        switch self {
        case .home:      return "Home"
        case .telemetry: return "Telemetry"
        case .tryon:     return "TRYON"
        case .standings: return "Standings"
        }
    }

    var icon: String {
        switch self {
        case .home:      return "house"
        case .telemetry: return "chart.line.uptrend.xyaxis"
        case .tryon:     return "headphones"
        case .standings: return "trophy"
        }
    }
}

struct RootTabView: View {
    @State private var tab: AppTab = .home
    @State private var swipeForward: Bool = true
    /// Single shared circuit selection across Telemetry and TryOn.
    @State private var circuitSelection: SharedCircuitSelection
    /// Owned here so the telemetry flow keeps its place when you switch tabs.
    @State private var telemetry: TelemetryModel
    /// Owned here so the standings prediction flow keeps its place when you switch tabs.
    @State private var standingsStore = StandingsPredictionStore()
    /// Owned here so the TRY-ON simulator keeps its place when you switch tabs.
    @State private var tryOnStore: TryOnStore

    init() {
        let sharedCircuit = SharedCircuitSelection()
        _circuitSelection = State(initialValue: sharedCircuit)
        _telemetry = State(initialValue: TelemetryModel(circuitSelection: sharedCircuit))
        _tryOnStore = State(initialValue: TryOnStore(circuitSelection: sharedCircuit))
    }

    var body: some View {
        ZStack {
            F1.background.ignoresSafeArea()

            switch tab {
            case .home:
                HomeView(onOpenTelemetry: {
                    telemetry.open(DemoMatchup.shared)
                    swipeForward = true
                    tab = .telemetry
                })
                .transition(.asymmetric(
                    insertion: .move(edge: swipeForward ? .trailing : .leading),
                    removal: .move(edge: swipeForward ? .leading : .trailing)
                ))
            case .telemetry:
                TelemetryFlowView(model: telemetry)
                    .transition(.asymmetric(
                        insertion: .move(edge: swipeForward ? .trailing : .leading),
                        removal: .move(edge: swipeForward ? .leading : .trailing)
                    ))
            case .tryon:
                TryOnFlowView(store: tryOnStore)
                    .transition(.asymmetric(
                        insertion: .move(edge: swipeForward ? .trailing : .leading),
                        removal: .move(edge: swipeForward ? .leading : .trailing)
                    ))
            case .standings:
                StandingsView(store: standingsStore)
                    .transition(.asymmetric(
                        insertion: .move(edge: swipeForward ? .trailing : .leading),
                        removal: .move(edge: swipeForward ? .leading : .trailing)
                    ))
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 30, coordinateSpace: .local)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy) * 1.5, abs(dx) > 60 else { return }
                    let tabs = AppTab.allCases
                    guard let currentIdx = tabs.firstIndex(of: tab) else { return }
                    if dx > 60, currentIdx + 1 < tabs.count {
                        swipeForward = true
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                            tab = tabs[currentIdx + 1]
                        }
                    } else if dx < -60, currentIdx - 1 >= 0 {
                        swipeForward = false
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                            tab = tabs[currentIdx - 1]
                        }
                    }
                }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) { tabBar }
        .sensoryFeedback(.impact(weight: .light), trigger: tab)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { t in
                Button {
                    if t == .tryon {
                        tryOnStore.backToHome()
                    } else if t == .standings {
                        standingsStore.mode = .predictor
                        standingsStore.step = .makePicks
                    }
                    tab = t
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: t.icon)
                            .font(.system(size: 22))
                            .frame(height: 24)
                        Text(t.title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(tab == t ? F1.red : .white)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            Capsule()
                .fill(Color.black.opacity(0.75))
                .background(.ultraThinMaterial, in: Capsule())
        }
        .overlay { Capsule().stroke(.white.opacity(0.18), lineWidth: 1) }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

struct PlaceholderScreen: View {
    let title: String
    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 10) {
                Text(title).font(.system(size: 28, weight: .black)).foregroundStyle(.white)
                Text("Coming soon").font(.system(size: 14)).foregroundStyle(F1.muted)
            }
        }
    }
}
