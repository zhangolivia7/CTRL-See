import XCTest
@testable import CTRLSeeCore

final class ClipHistoryTests: XCTestCase {
    func testRecordsAndTrims() {
        var history = ClipHistory()
        XCTAssertTrue(history.record("  hello  "))
        XCTAssertEqual(history.items.first?.text, "hello")
        XCTAssertFalse(history.record("   "))
        XCTAssertEqual(history.items.count, 1)
    }

    func testDuplicateBumpsCountInsteadOfAddingRow() {
        var history = ClipHistory()
        history.record("a@b.com")
        history.record("other")
        history.record("a@b.com")
        XCTAssertEqual(history.items.count, 2)
        XCTAssertEqual(history.items.first { $0.text == "a@b.com" }?.copyCount, 2)
    }

    func testFrequentAppearsAfterThreshold() {
        var history = ClipHistory()
        history.record("my address")
        history.record("my address")
        XCTAssertTrue(history.frequent.isEmpty)
        history.record("my address")
        XCTAssertEqual(history.frequent.map(\.text), ["my address"])
        // Frequent items are not repeated under Recent.
        XCTAssertTrue(history.recent.isEmpty)
    }

    func testPinnedLeavesOtherSections() {
        var history = ClipHistory()
        for _ in 0..<3 { history.record("pin me") }
        history.togglePin(history.items[0].id)
        XCTAssertEqual(history.pinned.count, 1)
        XCTAssertTrue(history.frequent.isEmpty)
        XCTAssertTrue(history.recent.isEmpty)
    }

    func testClearKeepsPinned() {
        var history = ClipHistory()
        history.record("keep")
        history.record("drop")
        history.togglePin(history.items.first { $0.text == "keep" }!.id)
        history.clearUnpinned()
        XCTAssertEqual(history.items.map(\.text), ["keep"])
    }

    func testLimitDropsOldestUnpinnedOnly() {
        var history = ClipHistory()
        history.maxUnpinned = 2
        let start = Date()
        history.record("one", now: start)
        history.togglePin(history.items[0].id)
        history.record("two", now: start.addingTimeInterval(1))
        history.record("three", now: start.addingTimeInterval(2))
        history.record("four", now: start.addingTimeInterval(3))
        XCTAssertEqual(Set(history.items.map(\.text)), ["one", "three", "four"])
    }

    func testSearchIsCaseAndDiacriticInsensitive() {
        var history = ClipHistory()
        history.record("Café reservation 7pm")
        history.record("unrelated")
        XCTAssertEqual(history.search("CAFE").count, 1)
        XCTAssertTrue(history.search("   ").isEmpty)
    }

    func testSecretsAreNeverStored() {
        var history = ClipHistory()
        XCTAssertFalse(history.record("sk-abcdefghijklmnopqrstuvwxyz123456"))
        XCTAssertFalse(history.record("ghp_abcdefghijklmnopqrstuvwxyz0123456789"))
        XCTAssertFalse(history.record("AKIAIOSFODNN7EXAMPLE"))
        XCTAssertFalse(history.record("4242 4242 4242 4242"))
        XCTAssertFalse(history.record("-----BEGIN RSA PRIVATE KEY-----\nabc"))
        XCTAssertTrue(history.items.isEmpty)
    }

    func testOrdinaryNumbersAreStored() {
        var history = ClipHistory()
        XCTAssertTrue(history.record("1234 5678 9012 3456")) // fails Luhn, so not a card
        XCTAssertTrue(history.record("Order #482910"))
    }

    func testRoundTripsThroughJSON() throws {
        var history = ClipHistory()
        history.record("persist me", sourceApp: "Safari")
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ClipHistory.self, from: encoder.encode(history))
        XCTAssertEqual(decoded.items.first?.text, "persist me")
        XCTAssertEqual(decoded.items.first?.sourceApp, "Safari")
    }
}
