#if os(macOS)
import AppKit

@MainActor enum Haptics {
    static func prepare() {}
    static func tick(intensity: CGFloat) {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
    static func rip() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}
#else
import UIKit

@MainActor enum Haptics {
    private static let fibers = UIImpactFeedbackGenerator(style: .light)
    private static let release = UIImpactFeedbackGenerator(style: .medium)
    static func prepare() { fibers.prepare(); release.prepare() }
    static func tick(intensity: CGFloat) {
        fibers.impactOccurred(intensity: intensity)
        prepare()
    }
    static func rip() { release.impactOccurred() }
}
#endif
