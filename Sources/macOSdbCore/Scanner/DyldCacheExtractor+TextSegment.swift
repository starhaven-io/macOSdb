import Foundation

extension DyldCacheExtractor {
    /// Bounds what a crafted segment size can make the scanner read. The largest
    /// tracked library, libsqlite3, has about 2 MiB of text.
    static let maxTextSegmentBytes = 16 * 1_024 * 1_024

    private enum MachOLayout {
        static let magic: UInt32 = 0xFEED_FACF       // MH_MAGIC_64
        static let headerSize = 32
        static let commandCountOffset = 16           // uint32_t ncmds
        static let commandsSizeOffset = 20           // uint32_t sizeofcmds
        static let maxCommandsBytes: UInt32 = 1_024 * 1_024
    }

    private enum SegmentCommandLayout {              // segment_command_64
        static let command: UInt32 = 0x19            // LC_SEGMENT_64
        static let size = 72
        static let commandSizeOffset = 4             // uint32_t cmdsize
        static let nameOffset = 8                    // char[16] segname
        static let vmSizeOffset = 32                 // uint64_t vmsize
    }

    /// Returns the size of the image's own `__TEXT` segment. A cache packs images
    /// back to back, so bytes past that size belong to another library. The size
    /// comes from the Mach-O header because the legacy image table does not record it.
    static func textSegmentSize(fileHandle: FileHandle, image: TranslatedAddress) -> UInt64? {
        guard let header = try? readData(
            fileHandle: fileHandle,
            at: image.fileOffset,
            length: MachOLayout.headerSize
        ), loadUInt32(header, at: 0) == MachOLayout.magic,
           let commandCount = loadUInt32(header, at: MachOLayout.commandCountOffset),
           let commandsSize = loadUInt32(header, at: MachOLayout.commandsSizeOffset),
           commandsSize <= MachOLayout.maxCommandsBytes,
           let commands = try? readData(fileHandle: fileHandle, length: Int(commandsSize)),
           commands.count == Int(commandsSize) else { return nil }

        let segmentName = Data("__TEXT".utf8) + Data(count: 10)
        var offset = 0
        for _ in 0..<commandCount {
            guard !Task.isCancelled,
                  let command = loadUInt32(commands, at: offset),
                  let commandSize = loadUInt32(commands, at: offset + SegmentCommandLayout.commandSizeOffset),
                  commandSize >= 8, Int(commandSize) <= commands.count - offset else { return nil }

            if command == SegmentCommandLayout.command, commandSize >= SegmentCommandLayout.size {
                let nameStart = offset + SegmentCommandLayout.nameOffset
                if commands.subdata(in: nameStart..<(nameStart + segmentName.count)) == segmentName {
                    let size = loadUInt64(commands, at: offset + SegmentCommandLayout.vmSizeOffset)
                    return size == 0 ? nil : size
                }
            }
            offset += Int(commandSize)
        }
        return nil
    }
}
