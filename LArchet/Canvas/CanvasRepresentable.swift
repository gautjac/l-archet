import SwiftUI

/// Bridges the UIKit `PencilCanvasView` into SwiftUI. A `Coordinator` exposes a `clear()`
/// hook and relays the squeeze flash up to the view layer.
struct CanvasRepresentable: UIViewRepresentable {
    let performance: Performance
    /// Bumped to request a clear of the canvas.
    var clearToken: Int
    /// Called when a squeeze fires, so the HUD can flash the new voix.
    var onSqueeze: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PencilCanvasView {
        let view = PencilCanvasView()
        view.performance = performance
        view.onSqueeze = onSqueeze
        context.coordinator.view = view
        context.coordinator.lastClear = clearToken
        return view
    }

    func updateUIView(_ uiView: PencilCanvasView, context: Context) {
        uiView.performance = performance
        uiView.onSqueeze = onSqueeze
        if clearToken != context.coordinator.lastClear {
            context.coordinator.lastClear = clearToken
            uiView.clear()
        }
    }

    final class Coordinator {
        weak var view: PencilCanvasView?
        var lastClear = 0
    }
}
