import SwiftUI
import Observation

// Stand-ins for SwiftUI API that is new in macOS 26 (Liquid Glass and friends), so the app also runs on
// macOS 15. On macOS 26 and later each one uses the real API; before that it falls back to the closest
// older look.

/// `GlassEffectContainer` on macOS 26; the plain content before.
struct GlassContainer<Content: View>: View {
    var spacing: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    /// Regular glass with a matching ID on macOS 26; a material background before.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, id: String, namespace: Namespace.ID) -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular, in: shape).glassEffectID(id, in: namespace)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.separator, lineWidth: 0.5))
        }
    }

    /// `safeAreaBar` on macOS 26; `safeAreaInset`, which lacks only the scroll edge effect, before.
    @ViewBuilder
    func safeAreaBarCompat<Bar: View>(
        edge: VerticalEdge, spacing: CGFloat? = nil, @ViewBuilder content: () -> Bar
    ) -> some View {
        if #available(macOS 26, *) {
            safeAreaBar(edge: edge, spacing: spacing, content: content)
        } else {
            safeAreaInset(edge: edge, spacing: spacing, content: content)
        }
    }
}

/// What `Observations` gives on macOS 26: the value now, then again after each change to what it read.
/// Built on `withObservationTracking`, for macOS 15. The stream ends when its consumer stops iterating.
func legacyObservations<Value: Sendable>(_ compute: @escaping @MainActor () -> Value) -> AsyncStream<Value> {
    AsyncStream { continuation in
        let loop = ObservationLoop { continuation.yield(compute()) }
        continuation.onTermination = { _ in
            Task { @MainActor in loop.isCancelled = true }
        }
        loop.track()
    }
}

/// Not generic: Swift 6.2 (Xcode 26) crashes while optimizing the deinit of a generic class here.
private final class ObservationLoop {
    /// Reads the observed values and yields them. What it reads is what the next change is tracked on.
    let body: @MainActor () -> Void
    var isCancelled = false

    init(body: @escaping @MainActor () -> Void) {
        self.body = body
    }

    func track() {
        guard !isCancelled else { return }
        withObservationTracking {
            body()
        } onChange: { [weak self] in
            Task { @MainActor in self?.track() }
        }
    }
}
