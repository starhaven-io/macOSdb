import Foundation

/// Builds the start of a 64-bit Mach-O image: a header, one `LC_SEGMENT_64`
/// command and the bytes that follow it.
enum DylibImageFixture {
    static let headerSize = 104

    static func image(
        contents: Data = Data(),
        textSize: UInt64? = nil,
        segmentName: String = "__TEXT",
        magic: UInt32 = 0xFEED_FACF,
        commandCount: UInt32 = 1,
        commandSize: UInt32 = 72,
        commandsSize: UInt32 = 72
    ) -> Data {
        var data = Data(count: headerSize)
        put(magic, at: 0, in: &data)
        put(commandCount, at: 16, in: &data)
        put(commandsSize, at: 20, in: &data)
        put(UInt32(0x19), at: 32, in: &data)
        put(commandSize, at: 36, in: &data)
        data.replaceSubrange(40..<(40 + segmentName.utf8.count), with: Data(segmentName.utf8))
        put(textSize ?? UInt64(headerSize + contents.count), at: 64, in: &data)
        return data + contents
    }

    static func put<Value: FixedWidthInteger>(_ value: Value, at offset: Int, in data: inout Data) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.replaceSubrange(offset..<(offset + $0.count), with: $0) }
    }
}
