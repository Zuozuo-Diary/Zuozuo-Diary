import Foundation
import UIKit
import ImageIO
import ZIPFoundation
import ZuozuoCore

struct PreparedBackup: Identifiable, Sendable {
    let id = UUID()
    let data: DiaryData
    let directory: URL
    var photos: URL { directory.appendingPathComponent("photos", isDirectory: true) }
    func discard() { try? FileManager.default.removeItem(at: directory) }
}

actor BackupService {
    static let limit = 250 * 1024 * 1024
    func export(repository: DiaryRepository) async throws -> URL {
        let data = try await repository.load()
        let bytes = try data.encoded()
        var total = bytes.count
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("export-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        try bytes.write(to: temp.appendingPathComponent("diary.json"))
        for name in data.photoNames {
            let size = try repository.photos.appendingPathComponent(name).resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            try require(size <= DiaryData.maxBytes, "单张照片超过 16 MB")
            total += size
        }
        try require(total <= Self.limit, "备份总量超过 250 MB")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("左左日记-\(DiaryDate.day(Date()))-\(UUID().uuidString.prefix(8)).zip")
        do {
            let archive = try Archive(url: url, accessMode: .create)
            try archive.addEntry(with: "diary.json", relativeTo: temp, compressionMethod: .deflate)
            for name in data.photoNames.sorted() {
                try archive.addEntry(with: "photos/" + name, fileURL: repository.photos.appendingPathComponent(name), compressionMethod: .deflate)
            }
            return url
        } catch { try? FileManager.default.removeItem(at: url); throw error }
    }
    func prepare(url: URL) throws -> PreparedBackup {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let fileSize = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        try require(fileSize <= Self.limit + 16 * 1024 * 1024, "压缩包过大")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("restore-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("photos"), withIntermediateDirectories: true)
        do {
            let archive = try Archive(url: url, accessMode: .read)
            var names = Set<String>(); var total = 0
            for entry in archive {
                let path = entry.path
                let valid = path == "diary.json" || (path.hasPrefix("photos/") && DiaryData.validPhotoName(String(path.dropFirst(7))))
                try require(entry.type == .file && valid, "备份包含不支持的文件路径")
                try require(names.insert(path).inserted && names.count <= 100001, "备份包含重复或过多文件")
                try require(entry.uncompressedSize <= UInt64(DiaryData.maxBytes), "备份中的单个文件过大")
                let destination = directory.appendingPathComponent(path)
                FileManager.default.createFile(atPath: destination.path, contents: nil)
                let output = try FileHandle(forWritingTo: destination)
                var fileSize = 0
                do {
                    let crc = try archive.extract(entry) { bytes in
                        total += bytes.count; fileSize += bytes.count
                        try require(total <= Self.limit && fileSize <= DiaryData.maxBytes, "备份解压后超过大小限制")
                        try output.write(contentsOf: bytes)
                    }
                    try output.close()
                    try require(crc == entry.checksum, "备份文件校验失败")
                } catch { try? output.close(); throw error }
            }
            try require(names.contains("diary.json"), "备份缺少 diary.json")
            let data = try DiaryData.decode(Data(contentsOf: directory.appendingPathComponent("diary.json")))
            for name in data.photoNames {
                let imageURL = directory.appendingPathComponent("photos").appendingPathComponent(name)
                let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil)
                try require(source != nil && CGImageSourceGetCount(source!) > 0, "备份缺少照片或照片已损坏")
                let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 64] as CFDictionary
                try require(CGImageSourceCreateThumbnailAtIndex(source!, 0, options) != nil, "备份中的照片无法解码")
            }
            return PreparedBackup(data: data, directory: directory)
        } catch { try? FileManager.default.removeItem(at: directory); throw error }
    }
}
