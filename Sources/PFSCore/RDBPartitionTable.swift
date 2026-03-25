import Foundation

public struct RDBPartitionTable: Sendable {
    public let rigidDiskBlockIndex: UInt32
    public let blockSize: Int
    public let partitions: [RDBPartition]

    public init(rigidDiskBlockIndex: UInt32, blockSize: Int, partitions: [RDBPartition]) {
        self.rigidDiskBlockIndex = rigidDiskBlockIndex
        self.blockSize = blockSize
        self.partitions = partitions
    }

    public static func parse(from data: Data, rigidDiskSearchLimit: Int = 16) throws -> RDBPartitionTable {
        let reader = BigEndianDataReader(data: data)
        let probeBlockSize = 512
        let searchLimit = min(rigidDiskSearchLimit, data.count / probeBlockSize)

        for blockIndex in 0..<searchLimit {
            let blockOffset = blockIndex * probeBlockSize
            guard try reader.readUInt32(at: blockOffset) == rigidDiskID else {
                continue
            }

            let blockSize = Int(try reader.readUInt32(at: blockOffset + 16))
            guard blockSize > 0, blockSize % 4 == 0 else {
                throw PFSCoreError.invalidBlock("RDB block size \(blockSize) is invalid")
            }

            let firstPartitionBlock = try reader.readUInt32(at: blockOffset + 28)
            let partitions = try parsePartitions(
                from: reader,
                blockSize: blockSize,
                firstPartitionBlock: firstPartitionBlock
            )

            return RDBPartitionTable(
                rigidDiskBlockIndex: UInt32(blockIndex),
                blockSize: blockSize,
                partitions: partitions
            )
        }

        throw PFSCoreError.unsupportedFormat("No Amiga Rigid Disk Block (RDSK) found in the first \(searchLimit) blocks")
    }

    private static func parsePartitions(
        from reader: BigEndianDataReader,
        blockSize: Int,
        firstPartitionBlock: UInt32
    ) throws -> [RDBPartition] {
        guard firstPartitionBlock != noBlock else {
            return []
        }

        var partitions: [RDBPartition] = []
        var visitedBlocks = Set<UInt32>()
        var currentBlock = firstPartitionBlock

        while currentBlock != noBlock {
            guard visitedBlocks.insert(currentBlock).inserted else {
                throw PFSCoreError.invalidBlock("RDB partition chain loops at block \(currentBlock)")
            }

            let blockOffset = try offset(forBlock: currentBlock, blockSize: blockSize, readerCount: reader.count)
            guard try reader.readUInt32(at: blockOffset) == partitionID else {
                throw PFSCoreError.invalidBlock("Expected PART block at block \(currentBlock)")
            }

            let nextBlockIndex = try reader.readUInt32(at: blockOffset + 16)
            let name = try parseBSTR(from: reader, offset: blockOffset + 36, maximumLength: 31)
            let environmentOffset = blockOffset + 128
            let environmentSize = try reader.readUInt32(at: environmentOffset)

            guard environmentSize >= 16 else {
                throw PFSCoreError.invalidBlock("Partition block \(currentBlock) has a truncated environment vector")
            }

            let sizeBlockLongwords = try reader.readUInt32(at: environmentOffset + 4)
            let surfaces = try reader.readUInt32(at: environmentOffset + 12)
            let sectorsPerBlock = try reader.readUInt32(at: environmentOffset + 16)
            let blocksPerTrack = try reader.readUInt32(at: environmentOffset + 20)
            let lowCylinder = try reader.readUInt32(at: environmentOffset + 36)
            let highCylinder = try reader.readUInt32(at: environmentOffset + 40)
            let bootPriority = Int32(bitPattern: try reader.readUInt32(at: environmentOffset + 60))
            let dosType = try reader.readUInt32(at: environmentOffset + 64)

            partitions.append(
                RDBPartition(
                    blockIndex: currentBlock,
                    name: name.isEmpty ? "PART\(partitions.count)" : name,
                    dosType: dosType,
                    lowCylinder: lowCylinder,
                    highCylinder: highCylinder,
                    surfaces: surfaces,
                    sectorsPerBlock: sectorsPerBlock,
                    blocksPerTrack: blocksPerTrack,
                    sizeBlockLongwords: sizeBlockLongwords,
                    bootPriority: bootPriority,
                    nextBlockIndex: nextBlockIndex == noBlock ? nil : nextBlockIndex
                )
            )

            currentBlock = nextBlockIndex
        }

        return partitions
    }

    private static func offset(forBlock blockIndex: UInt32, blockSize: Int, readerCount: Int) throws -> Int {
        let offset = Int(blockIndex) * blockSize
        guard offset >= 0, offset + blockSize <= readerCount else {
            throw PFSCoreError.invalidBlock("Block \(blockIndex) falls outside the image")
        }

        return offset
    }

    private static func parseBSTR(from reader: BigEndianDataReader, offset: Int, maximumLength: Int) throws -> String {
        let length = min(Int(try reader.readUInt8(at: offset)), maximumLength)
        guard length > 0 else {
            return ""
        }

        let bytes = try reader.readData(at: offset + 1, count: length)
        return String(decoding: bytes, as: UTF8.self)
    }

    private static let rigidDiskID: UInt32 = 0x5244534B
    private static let partitionID: UInt32 = 0x50415254
    private static let noBlock: UInt32 = 0xFFFF_FFFF
}

public struct RDBPartition: Sendable {
    public let blockIndex: UInt32
    public let name: String
    public let dosType: UInt32
    public let lowCylinder: UInt32
    public let highCylinder: UInt32
    public let surfaces: UInt32
    public let sectorsPerBlock: UInt32
    public let blocksPerTrack: UInt32
    public let sizeBlockLongwords: UInt32
    public let bootPriority: Int32
    public let nextBlockIndex: UInt32?

    public init(
        blockIndex: UInt32,
        name: String,
        dosType: UInt32,
        lowCylinder: UInt32,
        highCylinder: UInt32,
        surfaces: UInt32,
        sectorsPerBlock: UInt32,
        blocksPerTrack: UInt32,
        sizeBlockLongwords: UInt32,
        bootPriority: Int32,
        nextBlockIndex: UInt32?
    ) {
        self.blockIndex = blockIndex
        self.name = name
        self.dosType = dosType
        self.lowCylinder = lowCylinder
        self.highCylinder = highCylinder
        self.surfaces = surfaces
        self.sectorsPerBlock = sectorsPerBlock
        self.blocksPerTrack = blocksPerTrack
        self.sizeBlockLongwords = sizeBlockLongwords
        self.bootPriority = bootPriority
        self.nextBlockIndex = nextBlockIndex
    }

    public var firstPhysicalBlock: UInt64 {
        UInt64(lowCylinder) * UInt64(surfaces) * UInt64(blocksPerTrack)
    }

    public var physicalBlockCount: UInt64 {
        let cylinderCount = UInt64(highCylinder - lowCylinder + 1)
        return cylinderCount * UInt64(surfaces) * UInt64(blocksPerTrack)
    }

    public var logicalBlockSize: UInt32 {
        sizeBlockLongwords * 4
    }

    public var dosTypeString: String {
        let bytes: [UInt8] = [
            UInt8((dosType >> 24) & 0xFF),
            UInt8((dosType >> 16) & 0xFF),
            UInt8((dosType >> 8) & 0xFF),
            UInt8(dosType & 0xFF),
        ]

        return String(decoding: bytes, as: UTF8.self)
    }
}
