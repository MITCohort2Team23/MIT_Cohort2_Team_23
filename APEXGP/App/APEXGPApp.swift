// Created by Ameya Palamwar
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

enum AppTab: Hashable, CaseIterable {
    case home, telemetry, tryon, standings

    var title: String {
        switch self {
        case .home:      return "Home"
        case .telemetry: return "Telemetry"
        case .tryon:     return "Try-On"
        case .standings: return "Standings"
        }
    }

    var icon: String {
        switch self {
        case .home:      return "house.fill"
        case .telemetry: return "chart.line.uptrend.xyaxis"
        case .tryon:     return "headphones"
        case .standings: return "trophy.fill"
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
        tabContent
            .tint(F1.red)
            .onChange(of: tab) { _, newTab in
                if newTab == .tryon {
                    tryOnStore.backToHome()
                } else if newTab == .standings {
                    standingsStore.mode = .predictor
                    standingsStore.step = .makePicks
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

    @ViewBuilder
    private var tabContent: some View {
        let base = TabView(selection: $tab) {
            Tab(AppTab.home.title, systemImage: AppTab.home.icon, value: .home) {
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
            }

            Tab(AppTab.telemetry.title, systemImage: AppTab.telemetry.icon, value: .telemetry) {
                TelemetryFlowView(model: telemetry)
            }

            Tab(AppTab.tryon.title, systemImage: AppTab.tryon.icon, value: .tryon) {
                TryOnFlowView(store: tryOnStore)
                    .toolbarVisibility(isImmersive ? .hidden : .visible, for: .tabBar)
            }

            Tab(AppTab.standings.title, systemImage: AppTab.standings.icon, value: .standings) {
                StandingsView(store: standingsStore)
            }
        }

        if #available(iOS 26.0, *) {
            base.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            base
        }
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
