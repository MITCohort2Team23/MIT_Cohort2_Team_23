// Created by Ameya Palamwar
import SwiftUI

private struct FlowPulseModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .scaleEffect(pulsing ? 1.08 : 0.94)
                .opacity(pulsing ? 1 : 0.72)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulsing)
                .onAppear { pulsing = true }
        }
    }
}

private struct FlowRevealModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isVisible: Bool
    let order: Int

    func body(content: Content) -> some View {
        if reduceMotion {
            content
                .opacity(isVisible ? 1 : 0)
        } else {
            content
                .opacity(isVisible ? 1 : 0)
                .offset(y: isVisible ? 0 : 12)
                .animation(.easeOut(duration: 0.38).delay(Double(min(max(order, 0), 12)) * 0.045), value: isVisible)
        }
    }
}

private struct LiquidGlassControlModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool
    let fallbackFill: Color

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let base = tint.map { Glass.regular.tint($0) } ?? .regular
            let glass = interactive ? base.interactive() : base
            content.glassEffect(glass, in: shape)
        } else {
            content
                .background(fallbackFill, in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.14), lineWidth: 1))
        }
    }
}

struct LiquidGlassContainer<Content: View>: View {
    var spacing: CGFloat? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    func reveal(_ isVisible: Bool, _ order: Int) -> some View {
        modifier(FlowRevealModifier(isVisible: isVisible, order: order))
    }

    func pulse() -> some View { modifier(FlowPulseModifier()) }

    func flowCard(radius: CGFloat = 20, stroke: Color? = nil) -> some View {
        background(F1.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(stroke ?? Color.white.opacity(0.08), lineWidth: stroke == nil ? 1 : 1.5)
            )
    }

    /// Applies iOS 26 Liquid Glass strictly to floating controls and navigation elements.
    func liquidGlassControl<S: Shape>(
        in shape: S = Capsule(),
        tint: Color? = nil,
        interactive: Bool = true,
        fallbackFill: Color = F1.surface.opacity(0.85)
    ) -> some View {
        modifier(LiquidGlassControlModifier(
            shape: shape,
            tint: tint,
            interactive: interactive,
            fallbackFill: fallbackFill
        ))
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
