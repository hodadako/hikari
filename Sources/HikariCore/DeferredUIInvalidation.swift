import Foundation

/// Coalesces explicit UI invalidations, including child ObservableObject
/// forwarding, outside the synchronous update that requested them.
/// Each owner uses a single callback; repeated requests in the same turn
/// intentionally share one delivery.
@MainActor
public final class DeferredUIInvalidation {
    private var pending = false

    public init() {}

    public func request(_ invalidate: @escaping @MainActor () -> Void) {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pending = false
            invalidate()
        }
    }
}
