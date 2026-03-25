import Foundation

public struct PFSPartitionImage: Sendable {
    public let imageURL: URL
    public let partition: RDBPartition

    public init(imageURL: URL, partition: RDBPartition) {
        self.imageURL = imageURL
        self.partition = partition
    }

    public var blockSize: Int {
        Int(partition.logicalBlockSize)
    }

    public var partitionOffset: UInt64 {
        partition.firstPhysicalBlock * UInt64(blockSize)
    }

    public var partitionByteCount: UInt64 {
        partition.physicalBlockCount * UInt64(blockSize)
    }

    public func readBlock(_ blockIndex: UInt32, count: Int = 1) throws -> Data {
        guard count > 0 else {
            return Data()
        }

        let byteOffset = partitionOffset + UInt64(blockIndex) * UInt64(blockSize)
        let byteCount = UInt64(count) * UInt64(blockSize)
        guard byteOffset + byteCount <= partitionOffset + partitionByteCount else {
            throw PFSCoreError.invalidBlock("Partition block \(blockIndex) falls outside \(partition.name)")
        }

        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: imageURL)
        } catch {
            throw PFSCoreError.ioError(imageURL, underlying: error)
        }

        defer { try? handle.close() }

        do {
            try handle.seek(toOffset: byteOffset)
            guard let data = try handle.read(upToCount: Int(byteCount)), data.count == Int(byteCount) else {
                throw PFSCoreError.unsupportedFormat(
                    "Unexpected EOF while reading \(count) partition block(s) at \(blockIndex)"
                )
            }
            return data
        } catch let error as PFSCoreError {
            throw error
        } catch {
            throw PFSCoreError.ioError(imageURL, underlying: error)
        }
    }

    public func inspectVolume() throws -> PFSVolume {
        try PFSVolume.parse(from: self)
    }

    public func inspectRootDirectory() throws -> PFSDirectory? {
        try inspectVolume().rootDirectory
    }
}
