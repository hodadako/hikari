import XCTest
@testable import HikariCore

final class NativeLockMaintenanceScheduleTests: XCTestCase {
    func testStartupRequestsOnlyOneRefresh() {
        var state = NativeLockMaintenanceSchedule()
        state.requestRefresh()
        XCTAssertTrue(state.permitsMaintenance(at: 0))
        XCTAssertTrue(state.consumeRefresh())
        XCTAssertFalse(state.consumeRefresh())
    }

    func testPeriodicTickCannotConsumePreviousRequestDuringNewUnlockDelay() {
        var state = NativeLockMaintenanceSchedule()
        state.didUnlock(at: 10)
        // An old timer elapsed while locked; the next unlock must supersede it.
        state.didUnlock(at: 20)
        XCTAssertTrue(state.refreshRequested)
        XCTAssertFalse(state.permitsMaintenance(at: 20.65))
        XCTAssertFalse(state.permitsMaintenance(at: 21.999))
        XCTAssertTrue(state.permitsMaintenance(at: 22))
        XCTAssertTrue(state.consumeRefresh())
        XCTAssertFalse(state.consumeRefresh())
    }

    func testTransientFailureDoesNotRemoveUnlockDeadline() {
        var state = NativeLockMaintenanceSchedule()
        state.requestRefresh()
        XCTAssertTrue(state.consumeRefresh())
        state.didUnlock(at: 30)
        // A previous asynchronous pass failed after the new unlock arrived.
        state.requestRefresh()
        XCTAssertFalse(state.permitsMaintenance(at: 31))
        XCTAssertTrue(state.permitsMaintenance(at: 32))
    }

    func testUnlockDuringVerificationSurvivesCompletionWithFullDelay() {
        var state = NativeLockMaintenanceSchedule()
        state.requestRefresh()
        state.beginAerialVerification()
        XCTAssertFalse(state.refreshRequested)
        state.didUnlock(at: 10)
        XCTAssertFalse(state.permitsMaintenance(at: 15))
        state.cancel() // Relock while verification is still running.
        XCTAssertTrue(state.isVerifyingAerialMapping)
        state.didUnlock(at: 29)
        state.endAerialVerification()
        XCTAssertFalse(state.permitsMaintenance(at: 30))
        XCTAssertTrue(state.permitsMaintenance(at: 31))
        XCTAssertTrue(state.consumeRefresh())
        XCTAssertFalse(state.consumeRefresh())
    }

    func testSelectionDuringVerificationWaitsForLatestUnlock() {
        var state = NativeLockMaintenanceSchedule()
        var queue = NativeLockSelectionQueue()
        let latest = UUID()
        state.beginAerialVerification()
        queue.deferSelection(UUID())
        queue.deferSelection(latest)
        XCTAssertFalse(queue.takeIfReady(currentID: latest, available: state.permitsMaintenance(at: 25)))
        state.didUnlock(at: 29)
        state.endAerialVerification()
        XCTAssertFalse(queue.takeIfReady(currentID: latest, available: state.permitsMaintenance(at: 30)))
        XCTAssertTrue(queue.takeIfReady(currentID: latest, available: state.permitsMaintenance(at: 31)))
        XCTAssertFalse(queue.takeIfReady(currentID: latest, available: state.permitsMaintenance(at: 32)))
    }

    func testRelockAndStopDiscardPendingWork() {
        var state = NativeLockMaintenanceSchedule()
        state.didUnlock(at: 10)
        state.cancel()
        XCTAssertFalse(state.consumeRefresh())
        state.didUnlock(at: 11)
        XCTAssertFalse(state.permitsMaintenance(at: 12))
        XCTAssertTrue(state.permitsMaintenance(at: 13))
        state.cancel()
        XCTAssertFalse(state.refreshRequested)
    }
}
