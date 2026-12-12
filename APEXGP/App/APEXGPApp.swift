<<<<<<< HEAD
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

    private var isImmersive: Bool {
        tab == .tryon && tryOnStore.isImmersive
    }

    var body: some View {
        ZStack {
            F1.background.ignoresSafeArea()

            switch tab {
            case .home:
                HomeView(
                    tryOnStore: tryOnStore,
                    onOpenTelemetry: {
                        telemetry.open(DemoMatchup.shared)
                        tab = .telemetry
                    },
                    onStartSimulation: {
                        tryOnStore.quickStartSimulation()
                        tab = .tryon
                    }
                )
            case .telemetry:
                TelemetryFlowView(model: telemetry)
            case .tryon:
                TryOnFlowView(store: tryOnStore)
            case .standings:
                StandingsView(store: standingsStore)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isImmersive {
                tabBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: isImmersive)
        .statusBarHidden(isImmersive)
        .persistentSystemOverlays(isImmersive ? .hidden : .automatic)
        .sensoryFeedback(.impact(weight: .light), trigger: tab)
        .onAppear {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-TryOnTab") {
                tab = .tryon
            }
            if args.contains("-TryOnAutoSim") {
                tab = .tryon
                tryOnStore.startRace()
                if args.contains("-TryOnAutoStart") {
                    tryOnStore.beginSimulation()
                }
            }
            #endif
        }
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
=======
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

    private var isImmersive: Bool {
        tab == .tryon && tryOnStore.isImmersive
    }

    var body: some View {
        ZStack {
            F1.background.ignoresSafeArea()

            switch tab {
            case .home:
                HomeView(
                    tryOnStore: tryOnStore,
                    onOpenTelemetry: {
                        telemetry.open(DemoMatchup.shared)
                        tab = .telemetry
                    },
                    onStartSimulation: {
                        tryOnStore.quickStartSimulation()
                        tab = .tryon
                    }
                )
            case .telemetry:
                TelemetryFlowView(model: telemetry)
            case .tryon:
                TryOnFlowView(store: tryOnStore)
            case .standings:
                StandingsView(store: standingsStore)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isImmersive {
                tabBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.9), value: isImmersive)
        .statusBarHidden(isImmersive)
        .persistentSystemOverlays(isImmersive ? .hidden : .automatic)
        .sensoryFeedback(.impact(weight: .light), trigger: tab)
        .onAppear {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-TryOnTab") {
                tab = .tryon
            }
            if args.contains("-TryOnAutoSim") {
                tab = .tryon
                tryOnStore.startRace()
                if args.contains("-TryOnAutoStart") {
                    tryOnStore.beginSimulation()
                }
            }
            #endif
        }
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
