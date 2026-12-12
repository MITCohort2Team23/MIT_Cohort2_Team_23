<<<<<<< HEAD
import SwiftUI

private struct FlowPulseModifier: ViewModifier {
    @State private var pulsing = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(pulsing ? 1.08 : 0.94)
            .opacity(pulsing ? 1 : 0.72)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulsing)
            .onAppear { pulsing = true }
    }
}

extension View {
    func reveal(_ isVisible: Bool, _ order: Int) -> some View {
        opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 12)
            .animation(.easeOut(duration: 0.38).delay(Double(min(max(order, 0), 12)) * 0.045), value: isVisible)
    }

    func pulse() -> some View { modifier(FlowPulseModifier()) }

    func flowCard(radius: CGFloat = 20, stroke: Color? = nil) -> some View {
        background(F1.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(stroke ?? Color.white.opacity(0.08), lineWidth: stroke == nil ? 1 : 1.5)
            )
    }

    func flowTransition() -> some View {
        transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)),
                               removal: .opacity))
    }
}

extension Path {
    func flowPoint(at t: CGFloat) -> CGPoint {
        trimmedPath(from: 0, to: min(max(t, 0.002), 0.998)).currentPoint ?? .zero
    }
}
=======
import SwiftUI

private struct FlowPulseModifier: ViewModifier {
    @State private var pulsing = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(pulsing ? 1.08 : 0.94)
            .opacity(pulsing ? 1 : 0.72)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulsing)
            .onAppear { pulsing = true }
    }
}

extension View {
    func reveal(_ isVisible: Bool, _ order: Int) -> some View {
        opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 12)
            .animation(.easeOut(duration: 0.38).delay(Double(min(max(order, 0), 12)) * 0.045), value: isVisible)
    }

    func pulse() -> some View { modifier(FlowPulseModifier()) }

    func flowCard(radius: CGFloat = 20, stroke: Color? = nil) -> some View {
        background(F1.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(stroke ?? Color.white.opacity(0.08), lineWidth: stroke == nil ? 1 : 1.5)
            )
    }

    func flowTransition() -> some View {
        transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)),
                               removal: .opacity))
    }
}

extension Path {
    func flowPoint(at t: CGFloat) -> CGPoint {
        trimmedPath(from: 0, to: min(max(t, 0.002), 0.998)).currentPoint ?? .zero
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
