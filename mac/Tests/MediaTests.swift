import XCTest
@testable import CTRLSeeCore

final class RelativeTimeTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func label(secondsAgo: Double) -> String {
        RelativeTime.short(from: now.addingTimeInterval(-secondsAgo), to: now)
    }

    func testSecondsOnlyCountInFirstMinute() {
        XCTAssertEqual(label(secondsAgo: 0), "just now")
        XCTAssertEqual(label(secondsAgo: 4), "just now")
        XCTAssertEqual(label(secondsAgo: 12), "12s ago")
        XCTAssertEqual(label(secondsAgo: 59), "59s ago")
    }

    func testStopsCountingSecondsAtOneMinute() {
        XCTAssertEqual(label(secondsAgo: 60), "1m ago")
        XCTAssertEqual(label(secondsAgo: 119), "1m ago")
        XCTAssertEqual(label(secondsAgo: 125), "2m ago")
        XCTAssertEqual(label(secondsAgo: 3_599), "59m ago")
    }

    func testHoursDaysAndOlder() {
        XCTAssertEqual(label(secondsAgo: 3_600), "1h ago")
        XCTAssertEqual(label(secondsAgo: 86_399), "23h ago")
        XCTAssertEqual(label(secondsAgo: 86_400 * 3), "3d ago")
        XCTAssertFalse(label(secondsAgo: 86_400 * 10).contains("ago"))
    }

    func testFutureDatesDoNotGoNegative() {
        XCTAssertEqual(label(secondsAgo: -30), "just now")
    }
}

final class VectorDetectorTests: XCTestCase {
    func testDetectsSVG() {
        XCTAssertTrue(VectorDetector.looksLikeSVG(#"<svg xmlns="http://www.w3.org/2000/svg" width="24"><path d="M0 0"/></svg>"#))
        XCTAssertTrue(VectorDetector.looksLikeSVG("<?xml version=\"1.0\"?>\n<svg width=\"1\"></svg>\n"))
        XCTAssertTrue(VectorDetector.looksLikeSVG("  <SVG></SVG>  "))
    }

    func testRejectsNonSVG() {
        XCTAssertFalse(VectorDetector.looksLikeSVG("I love <svg> tags"))
        XCTAssertFalse(VectorDetector.looksLikeSVG("<div>hello</div>"))
        XCTAssertFalse(VectorDetector.looksLikeSVG("<svg width=\"1\">unterminated"))
    }

    func testDetectsFigmaClipboardHTML() {
        let html = "<meta charset='utf-8'><span data-metadata=\"<!--(figmeta)eyJ9(/figmeta)-->\"></span><span data-buffer=\"<!--(figma)abc(/figma)-->\"></span>"
        XCTAssertTrue(VectorDetector.isFigmaClipboardHTML(html))
        XCTAssertFalse(VectorDetector.isFigmaClipboardHTML("<p>just a paragraph</p>"))
    }
}

final class MediaHistoryTests: XCTestCase {
    func testSVGTextIsStoredAsVector() {
        var history = ClipHistory()
        history.record(#"<svg xmlns="http://www.w3.org/2000/svg"><circle r="4"/></svg>"#)
        history.record("plain note")
        XCTAssertEqual(history.items.first { $0.kind == .vector }?.label, "SVG")
        XCTAssertEqual(history.items.filter { $0.kind == .text }.count, 1)
    }

    func testRepeatImageBumpsInsteadOfDuplicating() {
        var history = ClipHistory()
        history.add(ClipItem(kind: .image, key: "img:abc", label: "Image", blob: "a.png", thumb: "a-thumb.png"))
        XCTAssertTrue(history.bump(key: "img:abc"))
        XCTAssertTrue(history.bump(key: "img:abc"))
        XCTAssertFalse(history.bump(key: "img:other"))
        XCTAssertEqual(history.items.count, 1)
        XCTAssertEqual(history.frequent.map(\.key), ["img:abc"])
    }

    func testMediaHasItsOwnLimit() {
        var history = ClipHistory()
        history.maxUnpinned = 100
        history.maxUnpinnedMedia = 2
        let start = Date()
        for i in 0..<4 {
            history.add(ClipItem(kind: .image, key: "img:\(i)", blob: "\(i).png",
                                 createdAt: start, lastCopiedAt: start.addingTimeInterval(Double(i))))
        }
        history.record("some text", now: start)
        XCTAssertEqual(history.items.filter { $0.kind == .image }.map(\.key).sorted(), ["img:2", "img:3"])
        XCTAssertEqual(history.items.filter { $0.kind == .text }.count, 1)
    }

    func testReferencedBlobsAndFilter() {
        var history = ClipHistory()
        history.add(ClipItem(kind: .image, key: "img:1", blob: "a.png", thumb: "a-t.png"))
        history.add(ClipItem(kind: .design, key: "design:1", blob: "d.plist"))
        history.add(ClipItem(kind: .files, key: "files:/x/v.mov", text: "v.mov", label: "v.mov", paths: ["/x/v.mov"]))
        history.record("hello")
        XCTAssertEqual(history.referencedBlobs, ["a.png", "a-t.png", "d.plist"])
        XCTAssertEqual(history.filtered([.image]).items.count, 1)
        XCTAssertEqual(history.filtered([.vector, .design]).items.map(\.kind), [.design])
    }

    func testSearchFindsMediaByTitleAndFileName() {
        var history = ClipHistory()
        history.add(ClipItem(kind: .image, key: "img:1", label: "Image", blob: "a.png"))
        history.add(ClipItem(kind: .files, key: "files:/x/demo.mov", text: "demo.mov", label: "demo.mov", paths: ["/x/demo.mov"]))
        XCTAssertEqual(history.search("image").count, 1)
        XCTAssertEqual(history.search("DEMO").first?.kind, .files)
    }

    func testDecodesHistorySavedByTheFirstVersion() throws {
        // Version 1 stored only text items, with no kind or key fields.
        let legacy = """
        {"items":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"old copy",
        "createdAt":"2026-12-17T12:00:00Z","lastCopiedAt":"2026-12-17T12:05:00Z",
        "copyCount":4,"pinned":true,"sourceApp":"Notion"}]}
        """
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let history = try decoder.decode(ClipHistory.self, from: Data(legacy.utf8))
        let item = try XCTUnwrap(history.items.first)
        XCTAssertEqual(item.kind, .text)
        XCTAssertEqual(item.key, "old copy")
        XCTAssertEqual(item.copyCount, 4)
        XCTAssertTrue(item.pinned)
    }
}

final class BlobStoreTests: XCTestCase {
    private func makeStore() -> BlobStore {
        BlobStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("ctrl-see-tests-\(UUID().uuidString)", isDirectory: true))
    }

    func testWriteReadAndPrune() throws {
        let store = makeStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }

        let keep = try store.write(Data([1, 2, 3]), ext: "png")
        let drop = try store.write(Data([4, 5]), ext: "png")
        XCTAssertEqual(store.read(keep), Data([1, 2, 3]))

        store.prune(keeping: [keep])
        XCTAssertNotNil(store.read(keep))
        XCTAssertNil(store.read(drop))
    }

    func testFilesAreOwnerOnly() throws {
        let store = makeStore()
        defer { try? FileManager.default.removeItem(at: store.directory) }
        let name = try store.write(Data([9]), ext: "png")
        let attrs = try FileManager.default.attributesOfItem(atPath: store.url(for: name).path)
        XCTAssertEqual(attrs[.posixPermissions] as? Int, 0o600)
    }

    func testSnapshotRoundTrip() throws {
        let snapshot = PasteboardSnapshot(items: [["public.html": Data("<p>hi</p>".utf8), "public.png": Data([7, 7])]])
        let decoded = try PasteboardSnapshot.decode(snapshot.encoded())
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.byteCount, 9 + 2)
    }

    func testHashIsStable() {
        XCTAssertEqual(sha256Hex(Data("abc".utf8)),
                       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}

final class StorageCapTests: XCTestCase {
    private func image(_ bytes: Int, age: TimeInterval, pinned: Bool = false) -> ClipItem {
        ClipItem(kind: .image, label: "Image", pinned: pinned, bytes: bytes)
            .withDate(Date(timeIntervalSince1970: age))
    }

    func testOldestUnpinnedImagesDropFirstWhenOverCap() {
        var history = ClipHistory()
        history.maxUnpinnedBytes = 100
        history.add(image(60, age: 1))
        history.add(image(60, age: 2))
        history.add(image(60, age: 3))
        XCTAssertEqual(history.items.map(\.bytes), [60])
        XCTAssertEqual(history.items.first?.lastCopiedAt, Date(timeIntervalSince1970: 3))
    }

    func testPinnedItemsAreNeverDroppedByTheCap() {
        var history = ClipHistory()
        history.maxUnpinnedBytes = 10
        history.add(image(500, age: 1, pinned: true))
        history.add(image(5, age: 2))
        history.add(image(5, age: 3))
        XCTAssertEqual(history.items.count, 3)
    }

    func testNewestItemSurvivesEvenIfItAloneIsOverTheCap() {
        var history = ClipHistory()
        history.maxUnpinnedBytes = 10
        history.add(image(500, age: 1))
        XCTAssertEqual(history.items.count, 1)
    }
}

private extension ClipItem {
    func withDate(_ date: Date) -> ClipItem {
        var copy = self
        copy.createdAt = date
        copy.lastCopiedAt = date
        return copy
    }
}

final class SecretAwarenessTests: XCTestCase {
    func testPasswordShapedTextIsBorderline() {
        XCTAssertTrue(SensitiveFilter.looksBorderline("Tr0ub4dor&3xQ"))
        XCTAssertTrue(SensitiveFilter.looksBorderline("kX9fQ2vLmZ8rT4wB7nC1pD6sY3hJ5aGe"))
    }

    func testOrdinaryCopiesAreNotBorderline() {
        for text in ["hello world", "Hello123", "olivia@example.com", "https://example.com/a?b=C1d2",
                     "123e4567-e89b-12d3-a456-426614174000", "/Users/olivia/Documents/Report-2026.pdf",
                     "The quick brown fox", "internationalization"] {
            XCTAssertFalse(SensitiveFilter.looksBorderline(text), text)
        }
    }

    func testBorderlineClipExpiresButNormalClipStays() {
        var history = ClipHistory()
        history.expiry = 60
        let t0 = Date(timeIntervalSince1970: 1_000)
        history.record("Tr0ub4dor&3xQ", now: t0)
        history.record("remember to buy milk", now: t0)
        XCTAssertFalse(history.purgeExpired(now: t0.addingTimeInterval(59)))
        XCTAssertTrue(history.purgeExpired(now: t0.addingTimeInterval(61)))
        XCTAssertEqual(history.items.map(\.text), ["remember to buy milk"])
    }

    func testPinningKeepsABorderlineClip() {
        var history = ClipHistory()
        let t0 = Date(timeIntervalSince1970: 1_000)
        history.record("Tr0ub4dor&3xQ", now: t0)
        history.togglePin(history.items[0].id)
        history.purgeExpired(now: t0.addingTimeInterval(10_000))
        XCTAssertEqual(history.items.count, 1)
    }

    func testCopyingAgainExtendsTheTimer() {
        var history = ClipHistory()
        history.expiry = 60
        let t0 = Date(timeIntervalSince1970: 1_000)
        history.record("Tr0ub4dor&3xQ", now: t0)
        history.record("Tr0ub4dor&3xQ", now: t0.addingTimeInterval(50))
        XCTAssertFalse(history.purgeExpired(now: t0.addingTimeInterval(100)))
    }
}

final class KeepSecretTests: XCTestCase {
    func testKeepStopsTheExpiryAndUnmasks() {
        var history = ClipHistory()
        let t0 = Date(timeIntervalSince1970: 1_000)
        history.record("Tr0ub4dor&3xQ", now: t0)
        XCTAssertTrue(history.items[0].isSecret)
        history.keep(history.items[0].id)
        XCTAssertFalse(history.items[0].isSecret)
        history.purgeExpired(now: t0.addingTimeInterval(10_000))
        XCTAssertEqual(history.items.count, 1)
    }

    func testPossibleSecretsAreNotSearchableOrFrequent() {
        var history = ClipHistory()
        for _ in 0..<4 { history.record("Tr0ub4dor&3xQ") }
        XCTAssertTrue(history.search("Tr0ub").isEmpty)
        XCTAssertTrue(history.frequent.isEmpty)
    }
}
