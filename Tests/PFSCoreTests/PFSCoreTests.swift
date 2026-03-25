import XCTest
@testable import PFSCore

final class PFSCoreTests: XCTestCase {
    func testBigEndianReaderReadsUInt32() throws {
        let reader = BigEndianDataReader(data: Data([0x50, 0x46, 0x53, 0x33]))
        XCTAssertEqual(try reader.readUInt32(at: 0), 0x50465333)
    }

    func testRDBPartitionTableParsesPartitionChain() throws {
        var image = Data(repeating: 0, count: 32 * 512)

        writeUInt32(0x5244534B, to: &image, at: 512)
        writeUInt32(512, to: &image, at: 512 + 16)
        writeUInt32(2, to: &image, at: 512 + 28)

        writePartition(
            to: &image,
            blockIndex: 2,
            nextBlockIndex: 3,
            name: "DH0",
            lowCylinder: 2,
            highCylinder: 9,
            surfaces: 4,
            sectorsPerBlock: 1,
            blocksPerTrack: 17,
            sizeBlockLongwords: 128,
            bootPriority: 0,
            dosType: 0x50465303
        )

        writePartition(
            to: &image,
            blockIndex: 3,
            nextBlockIndex: 0xFFFF_FFFF,
            name: "DH1",
            lowCylinder: 10,
            highCylinder: 19,
            surfaces: 4,
            sectorsPerBlock: 1,
            blocksPerTrack: 17,
            sizeBlockLongwords: 128,
            bootPriority: 5,
            dosType: 0x50465303
        )

        let partitionTable = try RDBPartitionTable.parse(from: image)

        XCTAssertEqual(partitionTable.rigidDiskBlockIndex, 1)
        XCTAssertEqual(partitionTable.blockSize, 512)
        XCTAssertEqual(partitionTable.partitions.map(\.name), ["DH0", "DH1"])
        XCTAssertEqual(partitionTable.partitions.map(\.firstPhysicalBlock), [136, 680])
        XCTAssertEqual(partitionTable.partitions.map(\.physicalBlockCount), [544, 680])
        XCTAssertEqual(partitionTable.partitions.map(\.dosTypeString), ["PFS\u{03}", "PFS\u{03}"])
        XCTAssertEqual(partitionTable.partitions.last?.bootPriority, 5)
    }

    func testRDBPartitionTableRejectsLoopingPartitionChain() throws {
        var image = Data(repeating: 0, count: 8 * 512)

        writeUInt32(0x5244534B, to: &image, at: 0)
        writeUInt32(512, to: &image, at: 16)
        writeUInt32(2, to: &image, at: 28)

        writePartition(
            to: &image,
            blockIndex: 2,
            nextBlockIndex: 2,
            name: "DH0",
            lowCylinder: 0,
            highCylinder: 1,
            surfaces: 1,
            sectorsPerBlock: 1,
            blocksPerTrack: 1,
            sizeBlockLongwords: 128,
            bootPriority: 0,
            dosType: 0x50465303
        )

        XCTAssertThrowsError(try RDBPartitionTable.parse(from: image)) { error in
            XCTAssertEqual(error.localizedDescription, "RDB partition chain loops at block 2")
        }
    }

    func testPFSVolumeParsesVolumeNameAndMetadataKinds() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        var image = Data(repeating: 0, count: 400 * 512)

        writeUInt32(0x50465301, to: &image, at: 0)
        writeUInt32(0x50465301, to: &image, at: 2 * 512)
        writeUInt32(0x0000077F, to: &image, at: 2 * 512 + 4)
        writeUInt32(0x00000006, to: &image, at: 2 * 512 + 8)
        image[2 * 512 + 20] = 5
        for (index, byte) in Array("Amiga".utf8).enumerated() {
            image[2 * 512 + 21 + index] = byte
        }

        writeASCII("BM", to: &image, at: 3 * 512)
        writeUInt32(1, to: &image, at: 3 * 512 + 4)
        writeUInt32(0, to: &image, at: 3 * 512 + 8)

        writeASCII("EX", to: &image, at: 8 * 512)
        writeASCII("MI", to: &image, at: 10 * 512)
        writeUInt32(1, to: &image, at: 10 * 512 + 4)
        writeUInt32(12, to: &image, at: 10 * 512 + 12)
        writeUInt32(14, to: &image, at: 10 * 512 + 16)
        writeUInt32(16, to: &image, at: 10 * 512 + 20)
        writeUInt32(18, to: &image, at: 10 * 512 + 24)

        for (offset, blockIndex) in [12, 14, 16, 18].enumerated() {
            let block = blockIndex * 512
            writeASCII("BM", to: &image, at: block)
            writeUInt32(1, to: &image, at: block + 4)
            writeUInt32(UInt32(offset), to: &image, at: block + 8)
            writeUInt32(0xFFFF_FFFF, to: &image, at: block + 12)
        }

        writeASCII("IB", to: &image, at: 326 * 512)
        writeUInt32(1, to: &image, at: 326 * 512 + 4)
        writeUInt32(0, to: &image, at: 326 * 512 + 8)
        writeUInt32(328, to: &image, at: 326 * 512 + 12)

        writeASCII("AB", to: &image, at: 328 * 512)
        writeUInt32(1, to: &image, at: 328 * 512 + 4)
        writeUInt32(0, to: &image, at: 328 * 512 + 8)
        writeUInt32(1, to: &image, at: 328 * 512 + 84)
        writeUInt32(330, to: &image, at: 328 * 512 + 88)

        writeASCII("DB", to: &image, at: 330 * 512)
        writeUInt32(1, to: &image, at: 330 * 512 + 4)
        writeUInt32(0, to: &image, at: 330 * 512 + 8)
        writeUInt32(5, to: &image, at: 330 * 512 + 12)
        writeUInt16(0x1AFD, to: &image, at: 330 * 512 + 20)
        writeUInt32(0x0000004C, to: &image, at: 330 * 512 + 22)
        writeUInt16(0x0001, to: &image, at: 330 * 512 + 26)
        writeUInt16(0x0004, to: &image, at: 330 * 512 + 36)
        for (index, byte) in Array("grep".utf8).enumerated() {
            image[330 * 512 + 38 + index] = byte
        }
        writeUInt16(0x1BFD, to: &image, at: 330 * 512 + 48)
        writeUInt32(0x00000052, to: &image, at: 330 * 512 + 50)
        writeUInt16(0x0002, to: &image, at: 330 * 512 + 54)
        writeUInt32(0x00000001, to: &image, at: 330 * 512 + 56)
        writeUInt32(0x00000002, to: &image, at: 330 * 512 + 60)
        image[330 * 512 + 64] = 0
        image[330 * 512 + 65] = 5
        for (index, byte) in Array("tools".utf8).enumerated() {
            image[330 * 512 + 66 + index] = byte
        }
        writeUInt16(0x1AFD, to: &image, at: 330 * 512 + 500)
        writeUInt16(19, to: &image, at: 330 * 512 + 516)

        writeASCII("DD", to: &image, at: 332 * 512)
        writeUInt32(2, to: &image, at: 332 * 512 + 4)
        writeUInt32(0, to: &image, at: 332 * 512 + 8)
        writeUInt32(0, to: &image, at: 332 * 512 + 12)
        image[332 * 512 + 48] = 6
        for (index, byte) in Array("readme".utf8).enumerated() {
            image[332 * 512 + 49 + index] = byte
        }

        writeASCII("DD", to: &image, at: 334 * 512)
        writeUInt32(2, to: &image, at: 334 * 512 + 4)
        writeUInt32(1, to: &image, at: 334 * 512 + 8)
        writeUInt32(0, to: &image, at: 334 * 512 + 12)
        image[334 * 512 + 64] = 9
        for (index, byte) in Array("installer".utf8).enumerated() {
            image[334 * 512 + 65 + index] = byte
        }

        writeASCII("EX", to: &image, at: 336 * 512)
        writeUInt32(0, to: &image, at: 336 * 512 + 4)
        writeUInt32(2, to: &image, at: 336 * 512 + 8)
        writeUInt32(332, to: &image, at: 336 * 512 + 144)
        writeUInt32(334, to: &image, at: 336 * 512 + 148)

        try image.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let partition = RDBPartition(
            blockIndex: 2,
            name: "DH0",
            dosType: 0x50465303,
            lowCylinder: 0,
            highCylinder: 63,
            surfaces: 1,
            sectorsPerBlock: 1,
            blocksPerTrack: 1,
            sizeBlockLongwords: 128,
            bootPriority: 0,
            nextBlockIndex: nil
        )

        let partitionImage = PFSPartitionImage(imageURL: url, partition: partition)
        let volume = try partitionImage.inspectVolume()
        let rootDirectory = try partitionImage.inspectRootDirectory()
        let inspectedImage = try PFSImage.open(at: url)
        let inspectedVolumes = try inspectedImage.inspectVolumes()
        let namedVolume = try inspectedImage.inspectVolume(named: "DH0")

        XCTAssertEqual(volume.partitionName, "DH0")
        XCTAssertEqual(volume.volumeName, "Amiga")
        XCTAssertEqual(volume.rootReservedField, 0x0000077F)
        XCTAssertEqual(volume.rootFlagsOrVersion, 0x00000006)
        XCTAssertEqual(
            volume.metadataBlocks.map(\.kind),
            [.pfs, .pfs, .bitmap, .extents, .mapIndex, .bitmap, .bitmap, .bitmap, .bitmap, .indexBlock, .anodeBlock, .directoryBlock, .directoryDataBlock, .directoryDataBlock, .extents]
        )
        XCTAssertEqual(volume.metadataBlocks.map(\.blockIndex), [0, 2, 3, 8, 10, 12, 14, 16, 18, 326, 328, 330, 332, 334, 336])
        XCTAssertEqual(volume.bitmapIndex?.blockIndex, 10)
        XCTAssertEqual(volume.bitmapIndex?.bitmapBlockPointers, [12, 14, 16, 18])
        XCTAssertEqual(volume.bitmapBlocks.map(\.bitmapNumber), [0, 1, 2, 3])
        XCTAssertEqual(volume.indexBlocks.map(\.blockIndex), [326])
        XCTAssertEqual(volume.anodeBlocks.map(\.blockIndex), [328])
        XCTAssertEqual(volume.anodeBlocks.first?.candidateChildBlockPointers, [330])
        XCTAssertEqual(volume.anodeBlocks.first?.metadataLinkedBlockPointers, [330])
        XCTAssertEqual(volume.directoryBlocks.map(\.blockIndex), [330])
        XCTAssertEqual(volume.directoryBlocks.first?.records.map(\.name), ["grep", "tools"])
        XCTAssertEqual(volume.directoryBlocks.first?.records.first?.rawIdentifier, 0x1AFD)
        XCTAssertEqual(volume.directoryBlocks.first?.records.first?.rawSizeOrPointer, 0x0000004C)
        XCTAssertEqual(volume.directoryBlocks.first?.records.first?.rawMetadata1, 0x00000000)
        XCTAssertEqual(volume.directoryBlocks.first?.records.first?.rawMetadata2, 0x00000000)
        XCTAssertEqual(volume.directoryBlocks.first?.records.first?.rawEntryType, 0x00)
        XCTAssertEqual(volume.extentBlocks.map(\.blockIndex), [8, 336])
        XCTAssertEqual(volume.directoryDataBlocks.map(\.blockIndex), [332, 334])
        XCTAssertEqual(volume.directoryDataBlocks.first?.entryCandidates.map(\.name), ["readme"])
        XCTAssertEqual(volume.directoryEntryCandidates.map(\.name), ["grep", "tools", "readme", "installer"])
        XCTAssertEqual(volume.directoryRoutes.map(\.indexBlock.blockIndex), [326])
        XCTAssertEqual(volume.directoryRoutes.first?.directoryBlocks.map(\.blockIndex), [330])
        XCTAssertEqual(volume.directoryRoutes.first?.extentBlocks.map(\.blockIndex), [336])
        XCTAssertEqual(volume.directoryRoutes.first?.directoryDataBlocks.map(\.blockIndex), [332, 334])
        XCTAssertEqual(volume.directoryRoutes.first?.score, 427)
        XCTAssertEqual(volume.directories.count, 1)
        XCTAssertEqual(volume.directories.first?.entries.map(\.name), ["grep", "installer", "readme", "tools"])
        XCTAssertEqual(volume.directories.first?.displayEntries.map(\.displayName), ["grep", "installer", "readme", "tools"])
        XCTAssertEqual(volume.rootRoute?.indexBlock.blockIndex, 326)
        XCTAssertEqual(volume.rootDirectory?.indexBlock.blockIndex, 326)
        XCTAssertEqual(volume.rootDirectory?.extentBlocks.map(\.blockIndex), [336])
        XCTAssertEqual(volume.rootEntryCandidates.map(\.name), ["grep", "tools", "readme", "installer"])
        XCTAssertEqual(volume.rootStructuredRecords.map(\.name), ["grep", "tools"])
        XCTAssertEqual(volume.rootEntries.map(\.name), ["grep", "installer", "readme", "tools"])
        XCTAssertEqual(volume.rootDisplayEntries.map(\.displayName), ["grep", "installer", "readme", "tools"])
        XCTAssertEqual(volume.rootDisplayEntries.filter(\.hasCompanionInfo).count, 0)
        XCTAssertEqual(volume.rootEntries.first?.sourceKinds, [.directoryBlock])
        XCTAssertEqual(volume.rootEntries.first?.kind, .file)
        XCTAssertEqual(volume.rootEntries.first?.rawIdentifier, 0x1AFD)
        XCTAssertEqual(volume.rootEntries.first?.rawSizeOrPointer, 0x0000004C)
        XCTAssertEqual(volume.rootEntries.first?.rawFlags, 0x0001)
        XCTAssertEqual(volume.rootEntries.first?.likelyObjectReference, 0x0000004C)
        XCTAssertEqual(volume.rootEntries.first?.itemIdentifier, "330:20:6909:76")
        XCTAssertEqual(volume.rootEntries.first?.isInfoFile, false)
        XCTAssertEqual(volume.rootEntries.first?.baseName, "grep")
        XCTAssertEqual(volume.rootEntries.first?.companionName, nil)
        XCTAssertEqual(volume.rootEntries[1].isInfoFile, false)
        XCTAssertEqual(volume.rootEntries[1].baseName, "installer")
        XCTAssertEqual(volume.rootEntries[2].isInfoFile, false)
        XCTAssertEqual(volume.rootEntries[2].baseName, "readme")
        XCTAssertEqual(volume.rootEntries.last?.kind, .drawer)
        XCTAssertEqual(volume.rootEntries.last?.rawIdentifier, 0x1BFD)
        XCTAssertEqual(volume.rootEntries.last?.itemIdentifier, "330:48:7165:82")
        XCTAssertEqual(volume.rootEntries.last?.likelyObjectReference, 0x00000052)
        XCTAssertEqual(volume.rootEntries.last?.baseName, "tools")
        XCTAssertEqual(volume.rootEntries.last?.companionName, nil)
        XCTAssertEqual(volume.rootIndexBlock?.rootAnodeBlock, 328)
        XCTAssertEqual(volume.rootAnodeBlock?.rootDirectoryBlock, 330)
        XCTAssertEqual(volume.rootAnodeBlock?.metadataLinkedBlockPointers, [330])
        XCTAssertEqual(volume.rootDirectoryBlock?.entryCount, 5)
        XCTAssertEqual(volume.rootDirectoryExtensionBlock?.firstPointer, 332)
        XCTAssertEqual(volume.rootDirectoryExtensionBlock?.secondPointer, 334)
        XCTAssertEqual(volume.rootDirectoryDataBlocks.map(\.blockIndex), [332, 334])
        XCTAssertEqual(rootDirectory?.entries.map(\.name), ["grep", "installer", "readme", "tools"])
        XCTAssertEqual(inspectedVolumes.map(\.partitionName), ["DH0"])
        XCTAssertEqual(namedVolume.rootEntries.map(\.name), ["grep", "installer", "readme", "tools"])
    }

    private func writePartition(
        to data: inout Data,
        blockIndex: Int,
        nextBlockIndex: UInt32,
        name: String,
        lowCylinder: UInt32,
        highCylinder: UInt32,
        surfaces: UInt32,
        sectorsPerBlock: UInt32,
        blocksPerTrack: UInt32,
        sizeBlockLongwords: UInt32,
        bootPriority: Int32,
        dosType: UInt32
    ) {
        let baseOffset = blockIndex * 512
        writeUInt32(0x50415254, to: &data, at: baseOffset)
        writeUInt32(nextBlockIndex, to: &data, at: baseOffset + 16)

        let nameBytes = Array(name.utf8)
        data[baseOffset + 36] = UInt8(nameBytes.count)
        for (index, byte) in nameBytes.enumerated() {
            data[baseOffset + 37 + index] = byte
        }

        let environmentOffset = baseOffset + 128
        writeUInt32(16, to: &data, at: environmentOffset)
        writeUInt32(sizeBlockLongwords, to: &data, at: environmentOffset + 4)
        writeUInt32(surfaces, to: &data, at: environmentOffset + 12)
        writeUInt32(sectorsPerBlock, to: &data, at: environmentOffset + 16)
        writeUInt32(blocksPerTrack, to: &data, at: environmentOffset + 20)
        writeUInt32(lowCylinder, to: &data, at: environmentOffset + 36)
        writeUInt32(highCylinder, to: &data, at: environmentOffset + 40)
        writeUInt32(UInt32(bitPattern: bootPriority), to: &data, at: environmentOffset + 60)
        writeUInt32(dosType, to: &data, at: environmentOffset + 64)
    }

    private func writeUInt32(_ value: UInt32, to data: inout Data, at offset: Int) {
        data[offset] = UInt8((value >> 24) & 0xFF)
        data[offset + 1] = UInt8((value >> 16) & 0xFF)
        data[offset + 2] = UInt8((value >> 8) & 0xFF)
        data[offset + 3] = UInt8(value & 0xFF)
    }

    private func writeUInt16(_ value: UInt16, to data: inout Data, at offset: Int) {
        data[offset] = UInt8((value >> 8) & 0xFF)
        data[offset + 1] = UInt8(value & 0xFF)
    }

    private func writeASCII(_ string: String, to data: inout Data, at offset: Int) {
        for (index, byte) in string.utf8.enumerated() {
            data[offset + index] = byte
        }
    }
}
