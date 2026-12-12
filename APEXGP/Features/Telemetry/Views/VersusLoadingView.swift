<<<<<<< HEAD
import SwiftUI

struct VersusLoadingView: View {
    let matchup: Matchup
    let loadState: TelemetryLoadState
    let isLiveSession: Bool
    let onRetry: () -> Void
    let onBack: () -> Void
    let onDone: () -> Void

    @State private var enter = false
    @State private var progress: CGFloat = 0.12
    @State private var finished = false

    private var isFailed: Bool {
        if case .failed = loadState { return true }
        return false
    }

    private var statusMessage: String {
        switch loadState {
        case .idle:
            return "preparing telemetry..."
        case .loading(let msg):
            return msg
        case .loaded:
            return "telemetry ready"
        case .failed:
            return "telemetry unavailable"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            Text(isLiveSession ? "LIVE TELEMETRY" : "F1 TELEMETRY")
                .font(.system(size: 9, weight: .bold))
                .tracking(3)
                .foregroundStyle(isLiveSession ? F1.green : F1.muted)
            Spacer(minLength: 10)

            ZStack {
                HStack(spacing: 6) {
                    side(matchup.a, matchup.colorA, fromLeft: true)
                    side(matchup.b, matchup.colorB, fromLeft: false)
                }
                Text("VS").font(.system(size: 14, weight: .black)).foregroundStyle(.white)
                    .frame(width: 46, height: 46).background(F1.red, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 2))
                    .shadow(color: F1.red.opacity(0.8), radius: 14)
                    .scaleEffect(enter ? 1 : 0.2).opacity(enter ? 1 : 0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.35), value: enter)
            }

            Spacer(minLength: 20)

            Text("LET'S SEE HOW\nTHEY DROVE.")
                .font(.system(size: 30, weight: .black)).tracking(0.5).multilineTextAlignment(.center)
                .foregroundStyle(F1.fadeWhite)
                .opacity(enter ? 1 : 0).offset(y: enter ? 0 : 16)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.5), value: enter)

            if case .failed(let errorMsg) = loadState {
                errorPanel(errorMsg)
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
            } else {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.1))
                        Capsule()
                            .fill(LinearGradient(colors: [F1.red, F1.mclaren], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * progress)
                            .shadow(color: F1.red.opacity(0.8), radius: 6)
                    }
                }
                .frame(height: 5).padding(.horizontal, 40).padding(.top, 22)

                Text(statusMessage)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(F1.muted)
                    .padding(.top, 12)
            }

            Spacer(minLength: 24)

            if case .loaded = loadState {
                Text("tap to continue").font(.system(size: 9, weight: .medium))
                    .foregroundStyle(F1.muted.opacity(0.6)).padding(.bottom, 8)
            } else if !isFailed {
                Button("Cancel") { onBack() }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(F1.muted)
                    .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if case .loaded = loadState {
                onDone()
            }
        }
        .sensoryFeedback(.success, trigger: finished)
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { enter = true }
            withAnimation(.easeInOut(duration: 2.2)) {
                progress = loadState == .loaded ? 1.0 : 0.82
            }
        }
        .onChange(of: loadState) { _, newState in
            handleStateChange(newState)
        }
    }

    private func handleStateChange(_ state: TelemetryLoadState) {
        switch state {
        case .loading:
            withAnimation(.easeInOut(duration: 1.8)) { progress = 0.82 }
        case .loaded:
            withAnimation(.easeOut(duration: 0.35)) { progress = 1.0 }
            finished = true
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                if !Task.isCancelled { onDone() }
            }
        case .failed:
            withAnimation(.easeOut(duration: 0.2)) { progress = 0.0 }
        case .idle:
            break
        }
    }

    private func errorPanel(_ message: String) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.red)
                Text("Unable to Load Telemetry")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            }
            Text(message)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
                .lineLimit(4)

            HStack(spacing: 8) {
                Button(action: onBack) {
                    Text("Back")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(F1.surfaceHi, in: Capsule())
                }
                Button(action: onRetry) {
                    Text("Retry")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(F1.redGradient, in: Capsule())
                }
            }
        }
        .padding(14)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(F1.red.opacity(0.45), lineWidth: 1))
    }

    private func side(_ d: GPDriver, _ color: Color, fromLeft: Bool) -> some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                Capsule().fill(color.opacity(0.16)).overlay(Capsule().stroke(color.opacity(0.5), lineWidth: 1.5))
                Text(d.number).font(.system(size: 110, weight: .black, design: .rounded))
                    .foregroundStyle(color.opacity(0.45))
                    .frame(maxHeight: .infinity, alignment: .top).padding(.top, 20)
                SafePhoto(asset: d.asset).frame(width: 150, height: 230).clipShape(Capsule())
            }
            .frame(width: 150, height: 270)
            .shadow(color: color.opacity(0.5), radius: 18)

            VStack(spacing: 2) {
                Text(d.last).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                Text(d.team).font(.system(size: 9, weight: .medium)).foregroundStyle(F1.muted)
            }
        }
        .offset(x: enter ? 0 : (fromLeft ? -240 : 240))
        .opacity(enter ? 1 : 0)
        .animation(.spring(response: 0.7, dampingFraction: 0.75), value: enter)
    }
}

// MARK: 4.4 Results
=======
import SwiftUI

struct VersusLoadingView: View {
    let matchup: Matchup
    let loadState: TelemetryLoadState
    let isLiveSession: Bool
    let onRetry: () -> Void
    let onBack: () -> Void
    let onDone: () -> Void

    @State private var enter = false
    @State private var progress: CGFloat = 0.12
    @State private var finished = false

    private var isFailed: Bool {
        if case .failed = loadState { return true }
        return false
    }

    private var statusMessage: String {
        switch loadState {
        case .idle:
            return "preparing telemetry..."
        case .loading(let msg):
            return msg
        case .loaded:
            return "telemetry ready"
        case .failed:
            return "telemetry unavailable"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            Text(isLiveSession ? "LIVE TELEMETRY" : "F1 TELEMETRY")
                .font(.system(size: 9, weight: .bold))
                .tracking(3)
                .foregroundStyle(isLiveSession ? F1.green : F1.muted)
            Spacer(minLength: 10)

            ZStack {
                HStack(spacing: 6) {
                    side(matchup.a, matchup.colorA, fromLeft: true)
                    side(matchup.b, matchup.colorB, fromLeft: false)
                }
                Text("VS").font(.system(size: 14, weight: .black)).foregroundStyle(.white)
                    .frame(width: 46, height: 46).background(F1.red, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 2))
                    .shadow(color: F1.red.opacity(0.8), radius: 14)
                    .scaleEffect(enter ? 1 : 0.2).opacity(enter ? 1 : 0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.35), value: enter)
            }

            Spacer(minLength: 20)

            Text("LET'S SEE HOW\nTHEY DROVE.")
                .font(.system(size: 30, weight: .black)).tracking(0.5).multilineTextAlignment(.center)
                .foregroundStyle(F1.fadeWhite)
                .opacity(enter ? 1 : 0).offset(y: enter ? 0 : 16)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.5), value: enter)

            if case .failed(let errorMsg) = loadState {
                errorPanel(errorMsg)
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
            } else {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.1))
                        Capsule()
                            .fill(LinearGradient(colors: [F1.red, F1.mclaren], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * progress)
                            .shadow(color: F1.red.opacity(0.8), radius: 6)
                    }
                }
                .frame(height: 5).padding(.horizontal, 40).padding(.top, 22)

                Text(statusMessage)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(F1.muted)
                    .padding(.top, 12)
            }

            Spacer(minLength: 24)

            if case .loaded = loadState {
                Text("tap to continue").font(.system(size: 9, weight: .medium))
                    .foregroundStyle(F1.muted.opacity(0.6)).padding(.bottom, 8)
            } else if !isFailed {
                Button("Cancel") { onBack() }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(F1.muted)
                    .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if case .loaded = loadState {
                onDone()
            }
        }
        .sensoryFeedback(.success, trigger: finished)
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { enter = true }
            withAnimation(.easeInOut(duration: 2.2)) {
                progress = loadState == .loaded ? 1.0 : 0.82
            }
        }
        .onChange(of: loadState) { _, newState in
            handleStateChange(newState)
        }
    }

    private func handleStateChange(_ state: TelemetryLoadState) {
        switch state {
        case .loading:
            withAnimation(.easeInOut(duration: 1.8)) { progress = 0.82 }
        case .loaded:
            withAnimation(.easeOut(duration: 0.35)) { progress = 1.0 }
            finished = true
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                if !Task.isCancelled { onDone() }
            }
        case .failed:
            withAnimation(.easeOut(duration: 0.2)) { progress = 0.0 }
        case .idle:
            break
        }
    }

    private func errorPanel(_ message: String) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.red)
                Text("Unable to Load Telemetry")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            }
            Text(message)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
                .lineLimit(4)

            HStack(spacing: 8) {
                Button(action: onBack) {
                    Text("Back")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(F1.surfaceHi, in: Capsule())
                }
                Button(action: onRetry) {
                    Text("Retry")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(F1.redGradient, in: Capsule())
                }
            }
        }
        .padding(14)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(F1.red.opacity(0.45), lineWidth: 1))
    }

    private func side(_ d: GPDriver, _ color: Color, fromLeft: Bool) -> some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                Capsule().fill(color.opacity(0.16)).overlay(Capsule().stroke(color.opacity(0.5), lineWidth: 1.5))
                Text(d.number).font(.system(size: 110, weight: .black, design: .rounded))
                    .foregroundStyle(color.opacity(0.45))
                    .frame(maxHeight: .infinity, alignment: .top).padding(.top, 20)
                SafePhoto(asset: d.asset).frame(width: 150, height: 230).clipShape(Capsule())
            }
            .frame(width: 150, height: 270)
            .shadow(color: color.opacity(0.5), radius: 18)

            VStack(spacing: 2) {
                Text(d.last).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                Text(d.team).font(.system(size: 9, weight: .medium)).foregroundStyle(F1.muted)
            }
        }
        .offset(x: enter ? 0 : (fromLeft ? -240 : 240))
        .opacity(enter ? 1 : 0)
        .animation(.spring(response: 0.7, dampingFraction: 0.75), value: enter)
    }
}

// MARK: 4.4 Results
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
