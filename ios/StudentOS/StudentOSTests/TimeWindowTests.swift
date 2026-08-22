import XCTest
@testable import StudentOS

final class TimeWindowTests: XCTestCase {
    private let base = Fixtures.monday

    func testDurationAndMinutes() {
        let window = TimeWindow(start: base, minutes: 90)
        XCTAssertEqual(window.minutes, 90)
        XCTAssertEqual(window.duration, 5400, accuracy: 0.001)
    }

    func testOverlapAndIntersection() {
        let a = TimeWindow(start: base, minutes: 60)
        let b = TimeWindow(start: base.addingTimeInterval(1800), minutes: 60)
        XCTAssertTrue(a.overlaps(b))
        XCTAssertEqual(a.intersection(b)?.minutes, 30)

        let c = TimeWindow(start: base.addingTimeInterval(7200), minutes: 30)
        XCTAssertFalse(a.overlaps(c))
        XCTAssertNil(a.intersection(c))
    }

    func testSubtractingSplitsIntoTwo() {
        let day = TimeWindow(start: base, minutes: 240)
        let middle = TimeWindow(start: base.addingTimeInterval(3600), minutes: 60)
        let pieces = day.subtracting(middle)
        XCTAssertEqual(pieces.count, 2)
        XCTAssertEqual(pieces[0].minutes, 60)
        XCTAssertEqual(pieces[1].minutes, 120)
    }

    func testNormalisedMergesTouchingWindows() {
        let a = TimeWindow(start: base, minutes: 60)
        let b = TimeWindow(start: base.addingTimeInterval(3600), minutes: 60)
        XCTAssertEqual([a, b].normalised().count, 1)
        XCTAssertEqual([a, b].normalised().first?.minutes, 120)
    }

    func testSubtractingSetOfBusyWindows() {
        let day = TimeWindow(start: base, minutes: 480)
        let busy = [
            TimeWindow(start: base.addingTimeInterval(3600), minutes: 60),
            TimeWindow(start: base.addingTimeInterval(10_800), minutes: 30)
        ]
        let free = [day].subtracting(busy)
        XCTAssertEqual(free.totalMinutes, 480 - 90)
    }

    func testChunkingRespectsMinimum() {
        let window = TimeWindow(start: base, minutes: 100)
        let chunks = window.chunks(maxMinutes: 45, minMinutes: 30)
        XCTAssertEqual(chunks.count, 2)
        XCTAssertEqual(chunks[0].minutes, 45)
        XCTAssertEqual(chunks[1].minutes, 45)
    }

    func testMinuteRangeWrappingMidnight() {
        let night = MinuteRange(23 * 60, 7 * 60)
        XCTAssertTrue(night.wrapsMidnight)
        XCTAssertTrue(night.contains(minute: 2 * 60))
        XCTAssertFalse(night.contains(minute: 12 * 60))
        XCTAssertEqual(night.durationMinutes, 8 * 60)
    }
}
