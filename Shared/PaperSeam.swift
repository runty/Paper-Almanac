import Foundation

/// A brittle perforation under displacement control. Only the two exposed tips
/// can fail. Work spent separating a bridge can't be spent again by holding
/// still or reversing the same stroke. The seam survives putting the sheet down.
struct PaperSeam: Equatable {
    static let count = 60
    private(set) var left = 0
    private(set) var right = 0
    var broken: Int { left + right }
    var detached: Bool { broken == Self.count }

    init() {}

    /// A stored leaf is still held by at least one bridge.
    init?(left: Int, right: Int) {
        guard (0..<Self.count).contains(left), (0..<(Self.count - left)).contains(right) else { return nil }
        self.left = left
        self.right = right
    }

    mutating func breakBridge(fromLeft: Bool) {
        if fromLeft { left += 1 } else { right += 1 }
    }
}
