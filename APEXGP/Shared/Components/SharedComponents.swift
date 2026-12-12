<<<<<<< HEAD
import SwiftUI

/// Shared app background (one place, used by every tab).
struct Backdrop: View {
    var body: some View {
        ZStack {
            F1.background
            RadialGradient(colors: [F1.red.opacity(0.26), .clear],
                           center: .top, startRadius: 0, endRadius: 440)
            RadialGradient(colors: [F1.purple.opacity(0.10), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

/// SwiftUI-native haptic button (replaces UIImpactFeedbackGenerator & co).
struct HButton<Label: View>: View {
    var feedback: SensoryFeedback = .impact(weight: .medium)
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: { label() }
        .sensoryFeedback(feedback, trigger: taps)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct CountingText: View {
    let value: Double
    var body: some View {
        Text(value.formatted(.number.precision(.fractionLength(0))))
            .contentTransition(.numericText())
    }
}

struct CountUp: View {
    let to: Double
    var delay: Double = 0
    @State private var v: Double = 0
    var body: some View {
        CountingText(value: v)
            .onAppear { withAnimation(.easeOut(duration: 1.2).delay(delay)) { v = to } }
    }
}

struct LegendDot: View {
    let color: Color
    let name: String
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.82))
        }
    }
}

struct NameDot: View {
    let color: Color
    let name: String
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(name).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.85))
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2).fill(F1.red)
                .frame(width: 3, height: 14)
                .shadow(color: F1.red.opacity(0.8), radius: 4)
            Text(text).font(.system(size: 15, weight: .black)).tracking(0.3).foregroundStyle(.white)
        }
    }
}

/// Red uppercase eyebrow label used above screen titles.
struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 11, weight: .black)).tracking(2.5).foregroundStyle(F1.red)
    }
}

struct ScreenTitle: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: eyebrow)
            Text(title).font(.system(size: 32, weight: .black)).foregroundStyle(F1.fadeWhite)
            if let subtitle {
                Text(subtitle).font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
            }
        }
    }
}

struct CapsuleSearchField: View {
    let prompt: String
    @Binding var text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(F1.muted)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(F1.muted))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white).tint(F1.red).autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(F1.muted)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(F1.surface, in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 1))
    }
}

struct RedPillButton: View {
    let label: String
    var icon: String = "arrow.right"
    var feedback: SensoryFeedback = .impact(weight: .medium)
    let action: () -> Void
    var body: some View {
        HButton(feedback: feedback, action: action) {
            HStack(spacing: 8) {
                Text(label).font(.system(size: 14, weight: .bold))
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 15)
            .background(Capsule().fill(F1.redGradient))
            .shadow(color: F1.red.opacity(0.5), radius: 12, y: 4)
        }
        .buttonStyle(PressStyle())
    }
}

struct ReplayButton: View {
    let action: () -> Void
    var body: some View {
        HButton(feedback: .impact(weight: .light), action: action) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 10, weight: .bold))
                Text("Replay").font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(F1.muted)
        }
        .buttonStyle(.plain)
    }
}

/// Photo that fills its frame. If the asset is missing the faint silhouette behind it shows through.
struct SafePhoto: View {
    let asset: String
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(systemName: "person.fill")
                    .resizable().scaledToFit()
                    .foregroundStyle(.white.opacity(0.25)).padding(22)
                Image(asset)
                    .resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Loops a 0...cycle clock. Replay by passing a new `start`.
struct AnimClock<Content: View>: View {
    let start: Date
    let cycle: Double
    @ViewBuilder let content: (Double) -> Content
    var body: some View {
        TimelineView(.animation) { tl in
            content(max(0, tl.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: cycle))
        }
    }
}

struct TypewriterText: View {
    let text: String
    let start: Date
    var cps: Double = 55
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { tl in
            let n = min(text.count, max(0, Int(tl.date.timeIntervalSince(start) * cps)))
            ZStack(alignment: .topLeading) {
                Text(text).opacity(0)
                Text(String(text.prefix(n)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Shared Back Bar for Standings Flow

struct FlowBackBar: View {
    let title: String
    let action: () -> Void

    var body: some View {
        HButton(feedback: .impact(weight: .light), action: action) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(F1.surfaceHi, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(F1.muted)
                Spacer()
            }
        }
        .buttonStyle(PressStyle())
    }
}
=======
import SwiftUI

/// Shared app background (one place, used by every tab).
struct Backdrop: View {
    var body: some View {
        ZStack {
            F1.background
            RadialGradient(colors: [F1.red.opacity(0.26), .clear],
                           center: .top, startRadius: 0, endRadius: 440)
            RadialGradient(colors: [F1.purple.opacity(0.10), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

/// SwiftUI-native haptic button (replaces UIImpactFeedbackGenerator & co).
struct HButton<Label: View>: View {
    var feedback: SensoryFeedback = .impact(weight: .medium)
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: { label() }
        .sensoryFeedback(feedback, trigger: taps)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct CountingText: View {
    let value: Double
    var body: some View {
        Text(value.formatted(.number.precision(.fractionLength(0))))
            .contentTransition(.numericText())
    }
}

struct CountUp: View {
    let to: Double
    var delay: Double = 0
    @State private var v: Double = 0
    var body: some View {
        CountingText(value: v)
            .onAppear { withAnimation(.easeOut(duration: 1.2).delay(delay)) { v = to } }
    }
}

struct LegendDot: View {
    let color: Color
    let name: String
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.82))
        }
    }
}

struct NameDot: View {
    let color: Color
    let name: String
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(name).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.85))
        }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2).fill(F1.red)
                .frame(width: 3, height: 14)
                .shadow(color: F1.red.opacity(0.8), radius: 4)
            Text(text).font(.system(size: 15, weight: .black)).tracking(0.3).foregroundStyle(.white)
        }
    }
}

/// Red uppercase eyebrow label used above screen titles.
struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 11, weight: .black)).tracking(2.5).foregroundStyle(F1.red)
    }
}

struct ScreenTitle: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: eyebrow)
            Text(title).font(.system(size: 32, weight: .black)).foregroundStyle(F1.fadeWhite)
            if let subtitle {
                Text(subtitle).font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
            }
        }
    }
}

struct CapsuleSearchField: View {
    let prompt: String
    @Binding var text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(F1.muted)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(F1.muted))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white).tint(F1.red).autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(F1.muted)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(F1.surface, in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 1))
    }
}

struct RedPillButton: View {
    let label: String
    var icon: String = "arrow.right"
    var feedback: SensoryFeedback = .impact(weight: .medium)
    let action: () -> Void
    var body: some View {
        HButton(feedback: feedback, action: action) {
            HStack(spacing: 8) {
                Text(label).font(.system(size: 14, weight: .bold))
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 15)
            .background(Capsule().fill(F1.redGradient))
            .shadow(color: F1.red.opacity(0.5), radius: 12, y: 4)
        }
        .buttonStyle(PressStyle())
    }
}

struct ReplayButton: View {
    let action: () -> Void
    var body: some View {
        HButton(feedback: .impact(weight: .light), action: action) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 10, weight: .bold))
                Text("Replay").font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(F1.muted)
        }
        .buttonStyle(.plain)
    }
}

/// Photo that fills its frame. If the asset is missing the faint silhouette behind it shows through.
struct SafePhoto: View {
    let asset: String
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(systemName: "person.fill")
                    .resizable().scaledToFit()
                    .foregroundStyle(.white.opacity(0.25)).padding(22)
                Image(asset)
                    .resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Loops a 0...cycle clock. Replay by passing a new `start`.
struct AnimClock<Content: View>: View {
    let start: Date
    let cycle: Double
    @ViewBuilder let content: (Double) -> Content
    var body: some View {
        TimelineView(.animation) { tl in
            content(max(0, tl.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: cycle))
        }
    }
}

struct TypewriterText: View {
    let text: String
    let start: Date
    var cps: Double = 55
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { tl in
            let n = min(text.count, max(0, Int(tl.date.timeIntervalSince(start) * cps)))
            ZStack(alignment: .topLeading) {
                Text(text).opacity(0)
                Text(String(text.prefix(n)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Shared Back Bar for Standings Flow

struct FlowBackBar: View {
    let title: String
    let action: () -> Void

    var body: some View {
        HButton(feedback: .impact(weight: .light), action: action) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(F1.surfaceHi, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(F1.muted)
                Spacer()
            }
        }
        .buttonStyle(PressStyle())
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
