import Foundation
import XCTest
@testable import HikariCore

@MainActor
final class DeferredUIInvalidationTests: XCTestCase {
    func testRequestsAreDeferredAndCoalesced() async {
        let invalidation = DeferredUIInvalidation()
        var deliveries = 0
        for _ in 0..<5 {
            invalidation.request { deliveries += 1 }
        }
        XCTAssertEqual(deliveries, 0, "No synchronous publication during a view update")
        await drainMainQueue()
        XCTAssertEqual(deliveries, 1)

        invalidation.request { deliveries += 1 }
        XCTAssertEqual(deliveries, 1)
        await drainMainQueue()
        XCTAssertEqual(deliveries, 2)
    }

    func testReentrantRequestIsDeliveredOnLaterQueueTurn() async {
        let invalidation = DeferredUIInvalidation()
        var deliveries = 0
        invalidation.request {
            deliveries += 1
            invalidation.request { deliveries += 1 }
            XCTAssertEqual(deliveries, 1)
        }
        await drainMainQueue()
        await drainMainQueue()
        XCTAssertEqual(deliveries, 2)
    }

    private func drainMainQueue() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async { continuation.resume() }
        }
    }
}
