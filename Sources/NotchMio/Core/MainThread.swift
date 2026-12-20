import Foundation

/// Runs `body` on the main actor from callbacks that the compiler cannot prove are on the main thread
/// (C callbacks, NotificationCenter blocks, Core Audio listeners dispatched to the main queue).
@inline(__always)
func onMain(_ body: @escaping @MainActor () -> Void) {
    if Thread.isMainThread {
        MainActor.assumeIsolated(body)
    } else {
        DispatchQueue.main.async { MainActor.assumeIsolated(body) }
    }
}
