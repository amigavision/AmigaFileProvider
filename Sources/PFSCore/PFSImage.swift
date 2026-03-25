import Foundation

public struct PFSImage: Sendable {
    public let url: URL
    public let size: UInt64

    public init(url: URL, size: UInt64) {
        self.url = url
        self.size = size
    }

    public static func open(at url: URL) throws -> PFSImage {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])

        guard values.isRegularFile == true else {
            throw PFSCoreError.notARegularFile(url)
        }

        guard let fileSize = values.fileSize else {
            throw PFSCoreError.unreadableMetadata(url)
        }

        return PFSImage(url: url, size: UInt64(fileSize))
    }

    public func readPartitionTable() throws -> RDBPartitionTable {
        do {
            let data = try Data(contentsOf: url, options: [.mappedIfSafe])
            return try RDBPartitionTable.parse(from: data)
        } catch let error as PFSCoreError {
            throw error
        } catch {
            throw PFSCoreError.ioError(url, underlying: error)
        }
    }

    public func openPartition(named name: String) throws -> PFSPartitionImage {
        let partitionTable = try readPartitionTable()
        guard let partition = partitionTable.partitions.first(where: { $0.name == name }) else {
            throw PFSCoreError.unsupportedFormat("Partition \(name) not found")
        }

        return PFSPartitionImage(imageURL: url, partition: partition)
    }

    public func openPartition(index: Int = 0) throws -> PFSPartitionImage {
        let partitionTable = try readPartitionTable()
        guard partitionTable.partitions.indices.contains(index) else {
            throw PFSCoreError.unsupportedFormat("Partition index \(index) is out of range")
        }

        return PFSPartitionImage(imageURL: url, partition: partitionTable.partitions[index])
    }

    public func inspectVolumes() throws -> [PFSVolume] {
        let partitionTable = try readPartitionTable()

        return partitionTable.partitions.compactMap { partition in
            let partitionImage = PFSPartitionImage(imageURL: url, partition: partition)
            return try? partitionImage.inspectVolume()
        }
    }

    public func inspectVolume(named partitionName: String) throws -> PFSVolume {
        try openPartition(named: partitionName).inspectVolume()
    }
}
