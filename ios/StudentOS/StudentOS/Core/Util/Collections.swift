import Foundation

extension Sequence where Element: Hashable {
    /// Order-preserving de-duplication.
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension Double {
    func clamped(_ lower: Double, _ upper: Double) -> Double {
        Swift.min(upper, Swift.max(lower, self))
    }
}

extension Int {
    func clamped(_ lower: Int, _ upper: Int) -> Int {
        Swift.min(upper, Swift.max(lower, self))
    }
}
