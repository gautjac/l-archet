import CoreGraphics

/// A single rendered point of a drawn stroke, carrying the expressive data used both for
/// sound and for the glow visual.
struct StrokePoint {
    var location: CGPoint
    var force: CGFloat   // 0…1
    var width: CGFloat   // derived render width
}

/// A completed or in-progress stroke. Each stroke remembers the voix colour it was drawn
/// with so the canvas stays legible across instrument changes.
final class Stroke {
    var points: [StrokePoint] = []
    let colorIndex: Int
    var birth: CFTimeInterval
    init(colorIndex: Int, birth: CFTimeInterval) {
        self.colorIndex = colorIndex
        self.birth = birth
    }
}
