import Foundation
import Testing

@testable import macOSdbCore

@Suite("Dyld cache text segment tests")
struct DyldTextSegmentTests {
    enum TableFormat: CaseIterable {
        case legacy
        case text
    }

    private static let dylibPath = "/usr/lib/libbz2.1.0.dylib"

    @Test("Leaves out the library that follows in the cache", arguments: TableFormat.allCases)
    func excludesNeighbor(format: TableFormat) async throws {
        let library = DylibImageFixture.image(contents: Data("no version here".utf8))
        let neighbor = Data("neighbor 1.2.5".utf8)

        let data = try #require(try await extract(library + neighbor, format: format))

        #expect(data == library)
        let definition = try #require(dyldCacheComponents.first { $0.path == Self.dylibPath })
        #expect(await ComponentExtractor.extract(from: data, using: definition) == nil)
    }

    @Test("Reads a text segment past 2 MiB", arguments: TableFormat.allCases)
    func readsLargeTextSegment(format: TableFormat) async throws {
        let contents = Data(count: 3 * 1_024 * 1_024) + Data("bzip2 1.0.8".utf8)

        let data = try #require(try await extract(DylibImageFixture.image(contents: contents), format: format))

        #expect(data.suffix(11) == Data("bzip2 1.0.8".utf8))
    }

    @Test("Caps an oversized text segment", arguments: [UInt64(20 * 1_024 * 1_024), UInt64.max])
    func capsTextSegment(textSize: UInt64) async throws {
        let image = DylibImageFixture.image(contents: Data(count: 20 * 1_024 * 1_024), textSize: textSize)

        let data = try #require(try await extract(image, format: .legacy))

        #expect(data.count == DyldCacheExtractor.maxTextSegmentBytes)
    }

    @Test("Rejects an image whose text segment cannot be located", arguments: [
        DylibImageFixture.image(magic: 0xDEAD_BEEF),
        DylibImageFixture.image(segmentName: "__DATA"),
        DylibImageFixture.image(textSize: 0),
        DylibImageFixture.image(commandCount: 0),
        DylibImageFixture.image(segmentName: "__DATA", commandCount: .max, commandSize: 0),
        DylibImageFixture.image(commandSize: 71),
        DylibImageFixture.image(commandSize: .max),
        DylibImageFixture.image(commandsSize: 71),
        DylibImageFixture.image(commandsSize: .max),
        DylibImageFixture.image().prefix(103),
        DylibImageFixture.image().prefix(31)
    ])
    func rejectsMalformedImage(image: Data) async throws {
        #expect(try await extract(image, format: .legacy) == nil)
    }

    /// Writes a cache holding one named image followed by whatever `bytes` carries after it.
    private func extract(_ bytes: Data, format: TableFormat) async throws -> Data? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dyld-text-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: url) }

        var cache = Data(count: 0x200)
        cache.replaceSubrange(0..<15, with: Data("dyld_v1  arm64e".utf8))
        DylibImageFixture.put(UInt32(0x100), at: 16, in: &cache)
        DylibImageFixture.put(UInt32(1), at: 20, in: &cache)
        switch format {
        case .legacy:
            DylibImageFixture.put(UInt32(0xA0), at: 24, in: &cache)
            DylibImageFixture.put(UInt32(1), at: 28, in: &cache)
            DylibImageFixture.put(UInt64(0x1000), at: 0xA0, in: &cache)
            DylibImageFixture.put(UInt32(0xC0), at: 0xA0 + 24, in: &cache)
        case .text:
            DylibImageFixture.put(UInt64(0xA0), at: 136, in: &cache)
            DylibImageFixture.put(UInt64(1), at: 144, in: &cache)
            DylibImageFixture.put(UInt64(0x1000), at: 0xA0 + 16, in: &cache)
            DylibImageFixture.put(UInt32(0xC0), at: 0xA0 + 28, in: &cache)
        }
        let name = Data(Self.dylibPath.utf8)
        cache.replaceSubrange(0xC0..<(0xC0 + name.count), with: name)
        DylibImageFixture.put(UInt64(0x1000), at: 0x100, in: &cache)
        DylibImageFixture.put(UInt64(bytes.count), at: 0x108, in: &cache)
        DylibImageFixture.put(UInt64(0x200), at: 0x110, in: &cache)
        try (cache + bytes).write(to: url)

        return await DyldCacheExtractor.extractDylibData(
            cachePath: url, dylibPath: Self.dylibPath, confinedTo: url.deletingLastPathComponent()
        )
    }
}
