import XCTest
import UIKit
import PDFKit
import ZIPFoundation
import ZuozuoCore
@testable import ZuozuoViews

final class IOSIntegrationTests: XCTestCase {
    var root: URL!
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("integration-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { if let root { try FileManager.default.removeItem(at: root) } }
    func sample() -> DiaryData {
        var data = DiaryData(); var pet = Pet(); pet.id = "pet"; pet.name = "测试猫"; data.pets = [pet]
        var entry = Entry(); entry.petId = pet.id; entry.type = "体重"; entry.at = "2026-12-06T09:00"; entry.details = ["体重(kg)": "3.2"]; data.entries = [entry]
        return data
    }
    @MainActor func jpg() -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).jpegData(withCompressionQuality: 0.8) { c in UIColor.green.setFill(); c.fill(CGRect(x: 0, y: 0, width: 8, height: 8)) }
    }
    func testAtomicValidationFailurePreservesOldData() async throws {
        let repo = try DiaryRepository(root: root); let original = sample(); try await repo.save(original)
        var invalid = original; invalid.entries[0].details["体重(kg)"] = "-1"
        do { try await repo.save(invalid); XCTFail("Invalid data was saved") } catch {}
        let reloaded = try await repo.load(); XCTAssertEqual(reloaded, original)
    }
    @MainActor func testBackupRoundTripWithPhotoAndSafeRestore() async throws {
        let repo = try DiaryRepository(root: root.appendingPathComponent("source")); var original = sample()
        let name = try await repo.addPhoto(jpg()); original.entries[0].photos = [name]; try await repo.save(original)
        let backupService = BackupService(); let zip = try await backupService.export(repository: repo)
        defer { try? FileManager.default.removeItem(at: zip) }
        let prepared = try await backupService.prepare(url: zip); defer { prepared.discard() }
        XCTAssertEqual(prepared.data, original)
        let target = try DiaryRepository(root: root.appendingPathComponent("target"))
        let restored = try await target.restore(data: prepared.data, stagedPhotos: prepared.photos)
        XCTAssertNotEqual(restored.entries[0].photos[0], name)
        XCTAssertEqual(restored.entries[0].details, original.entries[0].details)
        XCTAssertEqual(try Data(contentsOf: target.photos.appendingPathComponent(restored.entries[0].photos[0])), jpg())
        let again = try await target.load(); XCTAssertEqual(again, restored)
    }
    func zip(_ entries: [(String, Data)]) throws -> URL {
        let url = root.appendingPathComponent(UUID().uuidString + ".zip")
        let archive = try Archive(url: url, accessMode: .create)
        for (name, bytes) in entries {
            try archive.addEntry(with: name, type: .file, uncompressedSize: Int64(bytes.count), compressionMethod: .deflate) { position, count in bytes.subdata(in: Int(position)..<min(Int(position) + count, bytes.count)) }
        }
        return url
    }
    func testTraversalAndDuplicateArchivesRejected() async throws {
        for entries in [[("../escape", Data([1])), ("diary.json", try sample().encoded())], [("diary.json", try sample().encoded()), ("diary.json", try sample().encoded())]] {
            let url = try zip(entries)
            do { let prepared = try await BackupService().prepare(url: url); prepared.discard(); XCTFail("Unsafe archive was accepted") } catch {}
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("escape").path))
    }
    func testMissingAndCorruptPhotosRejected() async throws {
        var data = sample(); data.entries[0].photos = ["test.jpg"]
        for photos in [[], [("photos/test.jpg", Data("not-an-image".utf8))]] {
            let url = try zip([("diary.json", try data.encoded())] + photos)
            do { let prepared = try await BackupService().prepare(url: url); prepared.discard(); XCTFail("Missing or corrupt photo was accepted") } catch {}
        }
    }
    func testFailedRestoreDoesNotReplaceExistingDatabase() async throws {
        let repo = try DiaryRepository(root: root); let original = sample(); try await repo.save(original)
        var imported = sample(); imported.pets[0].name = "新猫"; imported.entries[0].photos = ["missing.jpg"]
        do { _ = try await repo.restore(data: imported, stagedPhotos: root); XCTFail("Restore should fail") } catch {}
        let current = try await repo.load(); XCTAssertEqual(current, original)
    }
    @MainActor func testPDFPreviewBytesAndPrivacy() throws {
        var data = sample(); var visit = Entry(); visit.petId = "pet"; visit.type = "就医"; visit.at = "2026-12-06T10:00"; visit.details = ["费用": "12.34", "就诊原因": "复查"]; visit.note = "PRIVATE-NOTE-SENTINEL"; data.entries.append(visit)
        let date = DiaryDate.parseDay("2026-12-06")!
        let summary = DiaryReports.summary(data: data, petID: "pet", anchor: date, monthly: true, now: date)
        let hidden = try ReportPDF.create(pet: data.pets[0], data: data, summary: summary, month: date, year: date, costs: false, notes: false)
        defer { try? FileManager.default.removeItem(at: hidden) }
        let document = try XCTUnwrap(PDFDocument(url: hidden))
        XCTAssertGreaterThanOrEqual(document.pageCount, 2)
        XCTAssertFalse(document.string?.contains("PRIVATE-NOTE-SENTINEL") ?? true)
        XCTAssertFalse(document.string?.contains("12.34") ?? true)
    }
    @MainActor func testPDFLongMultilineNoteKeepsTail() throws {
        var data = sample(); data.entries[0].note = String(repeating: "a\n", count: 500) + "END-OF-LONG-NOTE"
        let date = DiaryDate.parseDay("2026-12-06")!
        let summary = DiaryReports.summary(data: data, petID: "pet", anchor: date, monthly: true, now: date)
        let url = try ReportPDF.create(pet: data.pets[0], data: data, summary: summary, month: date, year: date, costs: false, notes: true)
        defer { try? FileManager.default.removeItem(at: url) }
        let pdf = try XCTUnwrap(PDFDocument(url: url))
        XCTAssertGreaterThan(pdf.pageCount, 3); XCTAssertTrue(pdf.string?.contains("END-OF-LONG-NOTE") ?? false)
    }
    @MainActor func testStoreCommitsOnlyValidChanges() async throws {
        let store = DiaryStore(root: root); await store.load()
        try await store.mutate { $0 = self.sample() }
        do { try await store.mutate { $0.pets[0].name = "" }; XCTFail("Invalid mutation was accepted") } catch {}
        XCTAssertEqual(store.pet?.name, "测试猫")
    }
    @MainActor func testStoreCannotSaveBeforeInitialLoad() async throws {
        let repo = try DiaryRepository(root: root); let original = sample(); try await repo.save(original)
        let store = DiaryStore(root: root)
        do { try await store.mutate { $0 = DiaryData() }; XCTFail("Save before load must be rejected") } catch {}
        let saved = try await repo.load(); XCTAssertEqual(saved, original)
        await store.load(); XCTAssertEqual(store.data, original)
    }
}
