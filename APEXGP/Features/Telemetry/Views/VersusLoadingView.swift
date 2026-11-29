import SwiftUI

struct VersusLoadingView: View {
    let matchup: Matchup
    let onDone: () -> Void

    @State private var enter = false
    @State private var progress: CGFloat = 0
    @State private var lineIndex = 0
    @State private var finished = false

    private let lines = ["pulling the telemetry...", "checking who braked late 👀",
                         "cooking the graphs 🍳", "almost there..."]

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            Text("F1 COMPANION").font(.system(size: 9, weight: .bold)).tracking(3).foregroundStyle(F1.muted)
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

            Text(lines[lineIndex])
                .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(F1.muted)
                .id(lineIndex).transition(.opacity.combined(with: .move(edge: .bottom))).padding(.top, 12)

            Spacer(minLength: 30)
            Text("tap to skip").font(.system(size: 9, weight: .medium))
                .foregroundStyle(F1.muted.opacity(0.6)).padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { onDone() }
        .sensoryFeedback(.success, trigger: finished)
        .task {
            withAnimation(.easeOut(duration: 0.7)) { enter = true }
            withAnimation(.linear(duration: 3.0)) { progress = 1 }
            for i in 1..<lines.count {
                try? await Task.sleep(for: .milliseconds(750))
                if Task.isCancelled { return }
                withAnimation(.easeInOut(duration: 0.25)) { lineIndex = i }
            }
            try? await Task.sleep(for: .milliseconds(700))
            if Task.isCancelled { return }
            finished = true
            onDone()
        }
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
