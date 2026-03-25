import Foundation

public struct PFSVolume: Sendable {
    public let partitionName: String
    public let volumeName: String
    public let bootSignature: UInt32
    public let rootSignature: UInt32
    public let rootReservedField: UInt32
    public let rootFlagsOrVersion: UInt32
    public let metadataBlocks: [PFSMetadataBlock]
    public let indexBlocks: [PFSIndexBlock]
    public let anodeBlocks: [PFSAnodeBlock]
    public let directoryBlocks: [PFSDirectoryBlock]
    public let extentBlocks: [PFSExtentBlock]
    public let directoryDataBlocks: [PFSDirectoryDataBlock]
    public let directoryEntryCandidates: [PFSDirectoryEntryCandidate]
    public let directoryRoutes: [PFSDirectoryRouteCandidate]
    public let directories: [PFSDirectory]
    public let bitmapIndex: PFSBitmapIndexBlock?
    public let bitmapBlocks: [PFSBitmapBlock]
    public let rootRoute: PFSDirectoryRouteCandidate?
    public let rootDirectory: PFSDirectory?
    public let rootIndexBlock: PFSIndexBlock?
    public let rootAnodeBlock: PFSAnodeBlock?
    public let rootDirectoryBlock: PFSDirectoryBlock?
    public let rootDirectoryExtensionBlock: PFSExtentBlock?
    public let rootDirectoryDataBlocks: [PFSDirectoryDataBlock]
    public let rootEntryCandidates: [PFSDirectoryEntryCandidate]
    public let rootStructuredRecords: [PFSDirectoryBlockRecord]
    public let rootEntries: [PFSDirectoryEntry]
    public let rootDisplayEntries: [PFSDisplayEntry]

    public init(
        partitionName: String,
        volumeName: String,
        bootSignature: UInt32,
        rootSignature: UInt32,
        rootReservedField: UInt32,
        rootFlagsOrVersion: UInt32,
        metadataBlocks: [PFSMetadataBlock],
        indexBlocks: [PFSIndexBlock],
        anodeBlocks: [PFSAnodeBlock],
        directoryBlocks: [PFSDirectoryBlock],
        extentBlocks: [PFSExtentBlock],
        directoryDataBlocks: [PFSDirectoryDataBlock],
        directoryEntryCandidates: [PFSDirectoryEntryCandidate],
        directoryRoutes: [PFSDirectoryRouteCandidate],
        directories: [PFSDirectory],
        bitmapIndex: PFSBitmapIndexBlock?,
        bitmapBlocks: [PFSBitmapBlock],
        rootRoute: PFSDirectoryRouteCandidate?,
        rootDirectory: PFSDirectory?,
        rootIndexBlock: PFSIndexBlock?,
        rootAnodeBlock: PFSAnodeBlock?,
        rootDirectoryBlock: PFSDirectoryBlock?,
        rootDirectoryExtensionBlock: PFSExtentBlock?,
        rootDirectoryDataBlocks: [PFSDirectoryDataBlock],
        rootEntryCandidates: [PFSDirectoryEntryCandidate],
        rootStructuredRecords: [PFSDirectoryBlockRecord],
        rootEntries: [PFSDirectoryEntry],
        rootDisplayEntries: [PFSDisplayEntry]
    ) {
        self.partitionName = partitionName
        self.volumeName = volumeName
        self.bootSignature = bootSignature
        self.rootSignature = rootSignature
        self.rootReservedField = rootReservedField
        self.rootFlagsOrVersion = rootFlagsOrVersion
        self.metadataBlocks = metadataBlocks
        self.indexBlocks = indexBlocks
        self.anodeBlocks = anodeBlocks
        self.directoryBlocks = directoryBlocks
        self.extentBlocks = extentBlocks
        self.directoryDataBlocks = directoryDataBlocks
        self.directoryEntryCandidates = directoryEntryCandidates
        self.directoryRoutes = directoryRoutes
        self.directories = directories
        self.bitmapIndex = bitmapIndex
        self.bitmapBlocks = bitmapBlocks
        self.rootRoute = rootRoute
        self.rootDirectory = rootDirectory
        self.rootIndexBlock = rootIndexBlock
        self.rootAnodeBlock = rootAnodeBlock
        self.rootDirectoryBlock = rootDirectoryBlock
        self.rootDirectoryExtensionBlock = rootDirectoryExtensionBlock
        self.rootDirectoryDataBlocks = rootDirectoryDataBlocks
        self.rootEntryCandidates = rootEntryCandidates
        self.rootStructuredRecords = rootStructuredRecords
        self.rootEntries = rootEntries
        self.rootDisplayEntries = rootDisplayEntries
    }

    public static func parse(from partitionImage: PFSPartitionImage) throws -> PFSVolume {
        let bootBlock = try partitionImage.readBlock(0)
        let rootBlock = try partitionImage.readBlock(2)
        let metadataProbeBlockCount = min(1024, Int(partitionImage.partition.physicalBlockCount))
        let metadataWindow = try partitionImage.readBlock(0, count: metadataProbeBlockCount)

        let bootReader = BigEndianDataReader(data: bootBlock)
        let rootReader = BigEndianDataReader(data: rootBlock)
        let bootSignature = try bootReader.readUInt32(at: 0)
        let rootSignature = try rootReader.readUInt32(at: 0)

        guard bootSignature >> 8 == 0x504653, rootSignature >> 8 == 0x504653 else {
            throw PFSCoreError.unsupportedFormat("Partition \(partitionImage.partition.name) does not start with a PFS signature")
        }

        let volumeNameLength = Int(try rootReader.readUInt8(at: 20))
        let volumeNameData = try rootReader.readData(at: 21, count: volumeNameLength)
        let volumeName = String(decoding: volumeNameData, as: UTF8.self)
        let metadataBlocks = try scanMetadataBlocks(in: metadataWindow, blockSize: partitionImage.blockSize)
        let bitmapIndex = try parseBitmapIndex(from: partitionImage, metadataBlocks: metadataBlocks)
        let bitmapBlocks = try parseBitmapBlocks(from: partitionImage, bitmapIndex: bitmapIndex)
        let indexBlocks = try parseIndexBlocks(from: partitionImage, metadataBlocks: metadataBlocks)
        let anodeBlocks = try parseAnodeBlocks(
            from: partitionImage,
            metadataBlocks: metadataBlocks,
            partitionBlockCount: UInt32(partitionImage.partition.physicalBlockCount)
        )
        let directoryBlocks = try parseDirectoryBlocks(from: partitionImage, metadataBlocks: metadataBlocks)
        let extentBlocks = try parseExtentBlocks(from: partitionImage, metadataBlocks: metadataBlocks)
        let directoryDataBlocks = try parseDirectoryDataBlocks(from: partitionImage, metadataBlocks: metadataBlocks)
        let directoryEntryCandidates = try parseDirectoryEntryCandidates(
            from: partitionImage,
            directoryBlocks: directoryBlocks,
            directoryDataBlocks: directoryDataBlocks
        )
        let directoryRoutes = deriveDirectoryRoutes(
            indexBlocks: indexBlocks,
            anodeBlocks: anodeBlocks,
            directoryBlocks: directoryBlocks,
            extentBlocks: extentBlocks,
            directoryDataBlocks: directoryDataBlocks,
            directoryEntryCandidates: directoryEntryCandidates
        )
        let directories = directoryRoutes.map(makeDirectory)
        let rootRoute = directoryRoutes.first(where: { !$0.entryCandidates.isEmpty }) ?? directoryRoutes.first
        let rootDirectory = rootRoute.map(makeDirectory)
        let rootIndexBlock = rootDirectory?.indexBlock
        let rootAnodeBlock = rootDirectory?.anodeBlock
        let rootDirectoryBlock = rootDirectory?.directoryBlocks.first
        let rootDirectoryExtensionBlock = rootDirectory?.extentBlocks.first
        let rootDirectoryDataBlocks = rootDirectory?.directoryDataBlocks ?? []
        let rootEntryCandidates = rootDirectory?.entryCandidates ?? []
        let rootStructuredRecords = rootDirectory?.structuredRecords ?? []
        let rootEntries = rootDirectory?.entries ?? []
        let rootDisplayEntries = rootDirectory?.displayEntries ?? []

        return PFSVolume(
            partitionName: partitionImage.partition.name,
            volumeName: volumeName,
            bootSignature: bootSignature,
            rootSignature: rootSignature,
            rootReservedField: try rootReader.readUInt32(at: 4),
            rootFlagsOrVersion: try rootReader.readUInt32(at: 8),
            metadataBlocks: metadataBlocks,
            indexBlocks: indexBlocks,
            anodeBlocks: anodeBlocks,
            directoryBlocks: directoryBlocks,
            extentBlocks: extentBlocks,
            directoryDataBlocks: directoryDataBlocks,
            directoryEntryCandidates: directoryEntryCandidates,
            directoryRoutes: directoryRoutes,
            directories: directories,
            bitmapIndex: bitmapIndex,
            bitmapBlocks: bitmapBlocks,
            rootRoute: rootRoute,
            rootDirectory: rootDirectory,
            rootIndexBlock: rootIndexBlock,
            rootAnodeBlock: rootAnodeBlock,
            rootDirectoryBlock: rootDirectoryBlock,
            rootDirectoryExtensionBlock: rootDirectoryExtensionBlock,
            rootDirectoryDataBlocks: rootDirectoryDataBlocks,
            rootEntryCandidates: rootEntryCandidates,
            rootStructuredRecords: rootStructuredRecords,
            rootEntries: rootEntries,
            rootDisplayEntries: rootDisplayEntries
        )
    }

    private static func deriveDirectoryRoutes(
        indexBlocks: [PFSIndexBlock],
        anodeBlocks: [PFSAnodeBlock],
        directoryBlocks: [PFSDirectoryBlock],
        extentBlocks: [PFSExtentBlock],
        directoryDataBlocks: [PFSDirectoryDataBlock],
        directoryEntryCandidates: [PFSDirectoryEntryCandidate]
    ) -> [PFSDirectoryRouteCandidate] {
        let directoryDataBlockByIndex = Dictionary(uniqueKeysWithValues: directoryDataBlocks.map { ($0.blockIndex, $0) })

        return indexBlocks
            .compactMap { indexBlock in
                guard let anodeBlock = anodeBlocks.first(where: { $0.blockIndex == indexBlock.rootAnodeBlock }) else {
                    return nil
                }

                var candidateBlockIndexes = anodeBlock.metadataLinkedBlockPointers
                if candidateBlockIndexes.isEmpty {
                    candidateBlockIndexes = anodeBlock.candidateChildBlockPointers
                }
                if !candidateBlockIndexes.contains(anodeBlock.rootDirectoryBlock) {
                    candidateBlockIndexes.append(anodeBlock.rootDirectoryBlock)
                }

                let routeDirectoryBlocks = candidateBlockIndexes.compactMap { blockIndex in
                    directoryBlocks.first(where: { $0.blockIndex == blockIndex })
                }
                let routeEntries = directoryEntryCandidates.filter { entry in
                    candidateBlockIndexes.contains(entry.blockIndex)
                }
                let routeExtentBlocks = extentBlocks
                    .filter { extentBlock in
                        let pointedBlockIndexes = [extentBlock.firstPointer, extentBlock.secondPointer]
                        let pointedDataBlocks = pointedBlockIndexes.compactMap { directoryDataBlockByIndex[$0] }
                        guard !pointedDataBlocks.isEmpty else {
                            return false
                        }

                        return extentBlock.nodeNumber == indexBlock.sequenceNumber || extentBlock.blockIndex >= indexBlock.blockIndex
                    }
                    .sorted { $0.blockIndex < $1.blockIndex }
                let routeDirectoryDataBlocks = routeExtentBlocks.flatMap { extentBlock in
                    [extentBlock.firstPointer, extentBlock.secondPointer].compactMap { directoryDataBlockByIndex[$0] }
                }
                let routeDataEntries = routeDirectoryDataBlocks.flatMap(\.entryCandidates)

                return PFSDirectoryRouteCandidate(
                    indexBlock: indexBlock,
                    anodeBlock: anodeBlock,
                    directoryBlocks: routeDirectoryBlocks,
                    extentBlocks: routeExtentBlocks,
                    directoryDataBlocks: routeDirectoryDataBlocks,
                    entryCandidates: routeEntries + routeDataEntries
                )
            }
            .sorted(by: sortDirectoryRoutes)
    }

    private static func sortDirectoryRoutes(
        lhs: PFSDirectoryRouteCandidate,
        rhs: PFSDirectoryRouteCandidate
    ) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }
        if lhs.indexBlock.sequenceNumber != rhs.indexBlock.sequenceNumber {
            return lhs.indexBlock.sequenceNumber > rhs.indexBlock.sequenceNumber
        }
        return lhs.indexBlock.blockIndex > rhs.indexBlock.blockIndex
    }

    private static func consolidateRootEntries(
        rootStructuredRecords: [PFSDirectoryBlockRecord],
        rootEntryCandidates: [PFSDirectoryEntryCandidate]
    ) -> [PFSDirectoryEntry] {
        var entriesByName: [String: PFSDirectoryEntry] = [:]

        for record in rootStructuredRecords {
            entriesByName[record.name] = PFSDirectoryEntry(
                name: record.name,
                sourceKinds: [.directoryBlock],
                directoryBlockRecord: record,
                kind: classifyEntryKind(record: record, fallbackName: record.name),
                itemIdentifier: makeEntryIdentifier(name: record.name, record: record),
                rawIdentifier: record.rawIdentifier,
                rawSizeOrPointer: record.rawSizeOrPointer,
                rawFlags: record.rawFlags,
                likelyObjectReference: record.rawSizeOrPointer,
                canonicalObjectReference: canonicalObjectReference(
                    rawSizeOrPointer: record.rawSizeOrPointer,
                    isInfoFile: record.name.hasSuffix(".info")
                ),
                isInfoFile: record.name.hasSuffix(".info"),
                baseName: baseName(for: record.name),
                companionName: nil
            )
        }

        for candidate in rootEntryCandidates {
            if var existing = entriesByName[candidate.name] {
                if !existing.sourceKinds.contains(candidate.sourceKind) {
                    existing.sourceKinds.append(candidate.sourceKind)
                }
                entriesByName[candidate.name] = existing
            } else {
                entriesByName[candidate.name] = PFSDirectoryEntry(
                    name: candidate.name,
                    sourceKinds: [candidate.sourceKind],
                    directoryBlockRecord: nil,
                    kind: classifyEntryKind(record: nil, fallbackName: candidate.name),
                    itemIdentifier: makeEntryIdentifier(name: candidate.name, record: nil),
                    rawIdentifier: nil,
                    rawSizeOrPointer: nil,
                    rawFlags: nil,
                    likelyObjectReference: nil,
                    canonicalObjectReference: nil,
                    isInfoFile: candidate.name.hasSuffix(".info"),
                    baseName: baseName(for: candidate.name),
                    companionName: nil
                )
            }
        }

        let sortedEntries = entriesByName.values.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }

        return linkCompanionEntries(sortedEntries)
    }

    private static func makeDirectory(from route: PFSDirectoryRouteCandidate) -> PFSDirectory {
        let structuredRecords = route.directoryBlocks.flatMap(\.records)
        let entries = consolidateRootEntries(
            rootStructuredRecords: structuredRecords,
            rootEntryCandidates: route.entryCandidates
        )

        return PFSDirectory(
            indexBlock: route.indexBlock,
            anodeBlock: route.anodeBlock,
            directoryBlocks: route.directoryBlocks,
            extentBlocks: route.extentBlocks,
            directoryDataBlocks: route.directoryDataBlocks,
            entryCandidates: route.entryCandidates,
            structuredRecords: structuredRecords,
            entries: entries,
            displayEntries: buildDisplayEntries(from: entries)
        )
    }

    private static func classifyEntryKind(
        record: PFSDirectoryBlockRecord?,
        fallbackName: String
    ) -> PFSDirectoryEntryKind {
        if let record {
            switch UInt8(record.rawIdentifier & 0x00FF) {
            case 0x02:
                return .drawer
            case 0xFD:
                return .file
            default:
                break
            }
        }

        if fallbackName.hasSuffix(".info") {
            return .file
        }

        return .unknown
    }

    private static func makeEntryIdentifier(
        name: String,
        record: PFSDirectoryBlockRecord?
    ) -> String {
        if let record {
            return "\(record.blockIndex):\(record.offset):\(record.rawIdentifier):\(record.rawSizeOrPointer)"
        }

        return "name:\(name)"
    }

    private static func canonicalObjectReference(
        rawSizeOrPointer: UInt32?,
        isInfoFile: Bool
    ) -> UInt32? {
        guard let rawSizeOrPointer else {
            return nil
        }

        if isInfoFile {
            return rawSizeOrPointer &+ 1
        }

        return rawSizeOrPointer
    }

    private static func baseName(for name: String) -> String {
        guard name.hasSuffix(".info") else {
            return name
        }

        return String(name.dropLast(5))
    }

    private static func linkCompanionEntries(_ entries: [PFSDirectoryEntry]) -> [PFSDirectoryEntry] {
        let entryNames = Set(entries.map(\.name))

        return entries.map { entry in
            let companionName: String?
            if entry.isInfoFile {
                companionName = entryNames.contains(entry.baseName) ? entry.baseName : nil
            } else {
                let infoName = "\(entry.baseName).info"
                companionName = entryNames.contains(infoName) ? infoName : nil
            }

            return PFSDirectoryEntry(
                name: entry.name,
                sourceKinds: entry.sourceKinds,
                directoryBlockRecord: entry.directoryBlockRecord,
                kind: entry.kind,
                itemIdentifier: entry.itemIdentifier,
                rawIdentifier: entry.rawIdentifier,
                rawSizeOrPointer: entry.rawSizeOrPointer,
                rawFlags: entry.rawFlags,
                likelyObjectReference: entry.likelyObjectReference,
                canonicalObjectReference: entry.canonicalObjectReference,
                isInfoFile: entry.isInfoFile,
                baseName: entry.baseName,
                companionName: companionName
            )
        }
    }

    private static func buildDisplayEntries(from entries: [PFSDirectoryEntry]) -> [PFSDisplayEntry] {
        let entriesByName = Dictionary(uniqueKeysWithValues: entries.map { ($0.name, $0) })
        var displayEntries: [PFSDisplayEntry] = []
        var consumed = Set<String>()

        for entry in entries {
            guard consumed.insert(entry.name).inserted else {
                continue
            }

            if entry.isInfoFile, let companionName = entry.companionName, let primaryEntry = entriesByName[companionName] {
                consumed.insert(companionName)
                displayEntries.append(
                    PFSDisplayEntry(
                        displayName: primaryEntry.name,
                        primaryEntry: primaryEntry,
                        companionInfoEntry: entry
                    )
                )
                continue
            }

            if let companionName = entry.companionName, let companionEntry = entriesByName[companionName], !entry.isInfoFile {
                consumed.insert(companionName)
                displayEntries.append(
                    PFSDisplayEntry(
                        displayName: entry.name,
                        primaryEntry: entry,
                        companionInfoEntry: companionEntry
                    )
                )
                continue
            }

            displayEntries.append(
                PFSDisplayEntry(
                    displayName: entry.name,
                    primaryEntry: entry,
                    companionInfoEntry: nil
                )
            )
        }

        return displayEntries.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }

    private static func scanMetadataBlocks(in data: Data, blockSize: Int) throws -> [PFSMetadataBlock] {
        let reader = BigEndianDataReader(data: data)
        let blockCount = data.count / blockSize
        var blocks: [PFSMetadataBlock] = []

        for blockIndex in 0..<blockCount {
            let offset = blockIndex * blockSize
            let signatureData = try reader.readData(at: offset, count: 4)
            let kind = PFSMetadataBlockKind(signatureData: signatureData)
            guard kind != .empty, kind != .unknown else {
                continue
            }

            blocks.append(
                PFSMetadataBlock(
                    blockIndex: UInt32(blockIndex),
                    kind: kind,
                    rawSignature: try reader.readUInt32(at: offset)
                )
            )
        }

        return blocks
    }

    private static func parseBitmapIndex(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock]
    ) throws -> PFSBitmapIndexBlock? {
        guard let mapIndexBlock = metadataBlocks.first(where: { $0.kind == .mapIndex }) else {
            return nil
        }

        let data = try partitionImage.readBlock(mapIndexBlock.blockIndex, count: 2)
        let reader = BigEndianDataReader(data: data)
        var bitmapBlockPointers: [UInt32] = []
        let startOffset = 12
        let totalWords = data.count / 4

        for wordIndex in (startOffset / 4)..<totalWords {
            let value = try reader.readUInt32(at: wordIndex * 4)
            guard value != 0 else {
                break
            }
            bitmapBlockPointers.append(value)
        }

        return PFSBitmapIndexBlock(
            blockIndex: mapIndexBlock.blockIndex,
            sequenceNumber: try reader.readUInt32(at: 4),
            bitmapBlockPointers: bitmapBlockPointers
        )
    }

    private static func parseBitmapBlocks(
        from partitionImage: PFSPartitionImage,
        bitmapIndex: PFSBitmapIndexBlock?
    ) throws -> [PFSBitmapBlock] {
        guard let bitmapIndex else {
            return []
        }

        return try bitmapIndex.bitmapBlockPointers.map { blockIndex in
            let data = try partitionImage.readBlock(blockIndex)
            let reader = BigEndianDataReader(data: data)
            return PFSBitmapBlock(
                blockIndex: blockIndex,
                sequenceNumber: try reader.readUInt32(at: 4),
                bitmapNumber: try reader.readUInt32(at: 8),
                checksumOrFlags: try reader.readUInt32(at: 12)
            )
        }
    }

    private static func parseIndexBlocks(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock]
    ) throws -> [PFSIndexBlock] {
        try metadataBlocks
            .filter { $0.kind == .indexBlock }
            .map { block in
                let data = try partitionImage.readBlock(block.blockIndex)
                let reader = BigEndianDataReader(data: data)
                return PFSIndexBlock(
                    blockIndex: block.blockIndex,
                    sequenceNumber: try reader.readUInt32(at: 4),
                    nodeNumber: try reader.readUInt32(at: 8),
                    rootAnodeBlock: try reader.readUInt32(at: 12)
                )
            }
    }

    private static func parseAnodeBlocks(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock],
        partitionBlockCount: UInt32
    ) throws -> [PFSAnodeBlock] {
        let metadataLinkedBlockIndexes = Set(
            metadataBlocks
                .filter { [.directoryBlock, .directoryDataBlock, .extents].contains($0.kind) }
                .map(\.blockIndex)
        )

        return try metadataBlocks
            .filter { $0.kind == .anodeBlock }
            .map { block in
                let data = try partitionImage.readBlock(block.blockIndex)
                let reader = BigEndianDataReader(data: data)
                let candidateChildBlockPointers = try extractCandidateChildBlockPointers(
                    from: reader,
                    blockByteCount: data.count,
                    partitionBlockCount: partitionBlockCount
                )
                let metadataLinkedBlockPointers = candidateChildBlockPointers.filter { metadataLinkedBlockIndexes.contains($0) }
                return PFSAnodeBlock(
                    blockIndex: block.blockIndex,
                    sequenceNumber: try reader.readUInt32(at: 4),
                    nodeNumber: try reader.readUInt32(at: 8),
                    entryCount: try reader.readUInt32(at: 84),
                    rootDirectoryBlock: try reader.readUInt32(at: 88),
                    candidateChildBlockPointers: candidateChildBlockPointers,
                    metadataLinkedBlockPointers: metadataLinkedBlockPointers
                )
            }
    }

    private static func extractCandidateChildBlockPointers(
        from reader: BigEndianDataReader,
        blockByteCount: Int,
        partitionBlockCount: UInt32
    ) throws -> [UInt32] {
        var pointers: [UInt32] = []
        var seen = Set<UInt32>()
        let tripletStride = 12

        for offset in stride(from: 16, to: blockByteCount - 8, by: tripletStride) {
            let pointer = try reader.readUInt32(at: offset + 4)
            guard pointer > 0, pointer < partitionBlockCount else {
                continue
            }
            if seen.insert(pointer).inserted {
                pointers.append(pointer)
            }
        }

        return pointers
    }

    private static func parseDirectoryBlocks(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock]
    ) throws -> [PFSDirectoryBlock] {
        try metadataBlocks
            .filter { $0.kind == .directoryBlock }
            .map { block in
                let data = try partitionImage.readBlock(block.blockIndex)
                let reader = BigEndianDataReader(data: data)
                return PFSDirectoryBlock(
                    blockIndex: block.blockIndex,
                    sequenceNumber: try reader.readUInt32(at: 4),
                    nodeNumber: try reader.readUInt32(at: 8),
                    entryCount: try reader.readUInt32(at: 12),
                    records: try extractDirectoryBlockRecords(
                        from: reader,
                        blockIndex: block.blockIndex,
                        blockByteCount: data.count
                    )
                )
            }
    }

    private static func extractDirectoryBlockRecords(
        from reader: BigEndianDataReader,
        blockIndex: UInt32,
        blockByteCount: Int
    ) throws -> [PFSDirectoryBlockRecord] {
        let recordOffset = 0x14
        let minimumRecordLength = 18
        var records: [PFSDirectoryBlockRecord] = []
        var seen = Set<String>()

        for offset in recordOffset...(blockByteCount - minimumRecordLength) {
            let rawIdentifier = try reader.readUInt16(at: offset)
            let rawEntryType = try reader.readUInt8(at: offset + 16)
            let nameLength = Int(try reader.readUInt8(at: offset + 17))
            guard rawIdentifier != 0, (2...31).contains(nameLength) else {
                continue
            }
            guard [0x02, 0xFD].contains(UInt8(rawIdentifier & 0x00FF)) else {
                continue
            }
            guard rawEntryType <= 4 else {
                continue
            }
            guard offset + 18 + nameLength <= blockByteCount else {
                continue
            }

            let nameData = try reader.readData(at: offset + 18, count: nameLength)
            let nameBytes = Array(nameData)
            guard isPlausibleEntryName(nameBytes) else {
                continue
            }
            let name = String(decoding: nameData, as: UTF8.self)
            let dedupeKey = "\(offset):\(name)"
            guard seen.insert(dedupeKey).inserted else {
                continue
            }

            records.append(
                PFSDirectoryBlockRecord(
                    blockIndex: blockIndex,
                    offset: UInt16(offset),
                    rawIdentifier: rawIdentifier,
                    rawSizeOrPointer: try reader.readUInt32(at: offset + 2),
                    rawFlags: try reader.readUInt16(at: offset + 6),
                    rawMetadata1: try reader.readUInt32(at: offset + 8),
                    rawMetadata2: try reader.readUInt32(at: offset + 12),
                    rawEntryType: rawEntryType,
                    name: name
                )
            )
        }

        return records.sorted { lhs, rhs in
            if lhs.offset != rhs.offset {
                return lhs.offset < rhs.offset
            }
            return lhs.name < rhs.name
        }
    }

    private static func parseExtentBlocks(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock]
    ) throws -> [PFSExtentBlock] {
        try metadataBlocks
            .filter { $0.kind == .extents }
            .map { block in
                let data = try partitionImage.readBlock(block.blockIndex)
                let reader = BigEndianDataReader(data: data)
                return PFSExtentBlock(
                    blockIndex: block.blockIndex,
                    sequenceNumber: try reader.readUInt32(at: 4),
                    nodeNumber: try reader.readUInt32(at: 8),
                    firstPointer: try reader.readUInt32(at: 144),
                    secondPointer: try reader.readUInt32(at: 148)
                )
            }
    }

    private static func parseDirectoryDataBlocks(
        from partitionImage: PFSPartitionImage,
        metadataBlocks: [PFSMetadataBlock]
    ) throws -> [PFSDirectoryDataBlock] {
        try metadataBlocks
            .filter { $0.kind == .directoryDataBlock }
            .map { block in
                let blockIndex = block.blockIndex
                let data = try partitionImage.readBlock(blockIndex)
                let reader = BigEndianDataReader(data: data)
                return PFSDirectoryDataBlock(
                    blockIndex: blockIndex,
                    sequenceNumber: try reader.readUInt32(at: 4),
                    nodeNumber: try reader.readUInt32(at: 8),
                    recordNumber: try reader.readUInt32(at: 12),
                    entryCandidates: extractEntryCandidates(
                        from: data,
                        blockIndex: blockIndex,
                        sourceKind: .directoryDataBlock
                    )
                )
            }
    }

    private static func parseDirectoryEntryCandidates(
        from partitionImage: PFSPartitionImage,
        directoryBlocks: [PFSDirectoryBlock],
        directoryDataBlocks: [PFSDirectoryDataBlock]
    ) throws -> [PFSDirectoryEntryCandidate] {
        var entries: [PFSDirectoryEntryCandidate] = []
        var seen = Set<String>()

        for block in directoryBlocks {
            for record in block.records {
                let entry = PFSDirectoryEntryCandidate(
                    blockIndex: record.blockIndex,
                    offset: record.offset,
                    sourceKind: .directoryBlock,
                    name: record.name
                )
                if seen.insert("\(entry.blockIndex):\(entry.offset):\(entry.name)").inserted {
                    entries.append(entry)
                }
            }

            let data = try partitionImage.readBlock(block.blockIndex)
            for entry in extractEntryCandidates(
                from: data,
                blockIndex: block.blockIndex,
                sourceKind: .directoryBlock
            ) {
                if seen.insert("\(entry.blockIndex):\(entry.name):\(entry.sourceKind.rawValue)").inserted {
                    entries.append(entry)
                }
            }
        }

        for block in directoryDataBlocks {
            for entry in block.entryCandidates {
                if seen.insert("\(entry.blockIndex):\(entry.name):\(entry.sourceKind.rawValue)").inserted {
                    entries.append(entry)
                }
            }
        }

        return entries.sorted {
            if $0.blockIndex == $1.blockIndex {
                return $0.offset < $1.offset
            }
            return $0.blockIndex < $1.blockIndex
        }
    }

    private static func extractEntryCandidates(
        from data: Data,
        blockIndex: UInt32,
        sourceKind: PFSDirectoryEntrySource
    ) -> [PFSDirectoryEntryCandidate] {
        let bytes = Array(data)
        var candidates: [PFSDirectoryEntryCandidate] = []
        var offset = 0

        while offset < bytes.count - 2 {
            let length = Int(bytes[offset])
            guard (3...64).contains(length) else {
                offset += 1
                continue
            }

            let nameStart = offset + 1
            let nameEnd = nameStart + length
            guard nameEnd <= bytes.count else {
                break
            }

            let nameBytes = Array(bytes[nameStart..<nameEnd])
            guard isPlausibleEntryName(nameBytes) else {
                offset += 1
                continue
            }

            if nameEnd < bytes.count {
                let trailing = bytes[nameEnd]
                if trailing != 0 && isAllowedNameByte(trailing) {
                    offset += 1
                    continue
                }
            }

            candidates.append(
                PFSDirectoryEntryCandidate(
                    blockIndex: blockIndex,
                    offset: UInt16(offset),
                    sourceKind: sourceKind,
                    name: String(decoding: nameBytes, as: UTF8.self)
                )
            )
            offset = nameEnd
        }

        return candidates
    }

    private static func isPlausibleEntryName(_ bytes: [UInt8]) -> Bool {
        guard !bytes.isEmpty else {
            return false
        }

        var hasLetter = false
        for byte in bytes {
            guard isAllowedNameByte(byte) else {
                return false
            }
            if (0x41...0x5A).contains(byte) || (0x61...0x7A).contains(byte) {
                hasLetter = true
            }
        }

        return hasLetter
    }

    private static func isAllowedNameByte(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x30...0x39, 0x41...0x5A, 0x61...0x7A:
            return true
        case 0x2E, 0x2D, 0x5F, 0x2B:
            return true
        default:
            return false
        }
    }
}

public struct PFSMetadataBlock: Sendable {
    public let blockIndex: UInt32
    public let kind: PFSMetadataBlockKind
    public let rawSignature: UInt32
}

public enum PFSMetadataBlockKind: String, Sendable {
    case pfs
    case bitmap
    case extents
    case mapIndex
    case indexBlock
    case anodeBlock
    case directoryBlock
    case directoryDataBlock
    case empty
    case unknown

    public init(signatureData: Data) {
        if signatureData == Data([0x00, 0x00, 0x00, 0x00]) {
            self = .empty
            return
        }

        let ascii = String(decoding: signatureData.prefix(2), as: UTF8.self)
        switch ascii {
        case "PF":
            self = .pfs
        case "BM":
            self = .bitmap
        case "EX":
            self = .extents
        case "MI":
            self = .mapIndex
        case "IB":
            self = .indexBlock
        case "AB":
            self = .anodeBlock
        case "DB":
            self = .directoryBlock
        case "DD":
            self = .directoryDataBlock
        default:
            self = .unknown
        }
    }
}

public struct PFSBitmapIndexBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let bitmapBlockPointers: [UInt32]
}

public struct PFSBitmapBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let bitmapNumber: UInt32
    public let checksumOrFlags: UInt32
}

public struct PFSIndexBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let nodeNumber: UInt32
    public let rootAnodeBlock: UInt32
}

public struct PFSAnodeBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let nodeNumber: UInt32
    public let entryCount: UInt32
    public let rootDirectoryBlock: UInt32
    public let candidateChildBlockPointers: [UInt32]
    public let metadataLinkedBlockPointers: [UInt32]
}

public struct PFSDirectoryBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let nodeNumber: UInt32
    public let entryCount: UInt32
    public let records: [PFSDirectoryBlockRecord]
}

public struct PFSDirectoryDataBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let nodeNumber: UInt32
    public let recordNumber: UInt32
    public let entryCandidates: [PFSDirectoryEntryCandidate]
}

public struct PFSDirectoryEntryCandidate: Sendable {
    public let blockIndex: UInt32
    public let offset: UInt16
    public let sourceKind: PFSDirectoryEntrySource
    public let name: String
}

public struct PFSDirectoryBlockRecord: Sendable {
    public let blockIndex: UInt32
    public let offset: UInt16
    public let rawIdentifier: UInt16
    public let rawSizeOrPointer: UInt32
    public let rawFlags: UInt16
    public let rawMetadata1: UInt32
    public let rawMetadata2: UInt32
    public let rawEntryType: UInt8
    public let name: String
}

public struct PFSDirectoryRouteCandidate: Sendable {
    public let indexBlock: PFSIndexBlock
    public let anodeBlock: PFSAnodeBlock
    public let directoryBlocks: [PFSDirectoryBlock]
    public let extentBlocks: [PFSExtentBlock]
    public let directoryDataBlocks: [PFSDirectoryDataBlock]
    public let entryCandidates: [PFSDirectoryEntryCandidate]

    public var score: Int {
        let structuredRecordCount = directoryBlocks.reduce(0) { partial, block in
            partial + block.records.count
        }
        return entryCandidates.count * 100 + structuredRecordCount * 10 + directoryBlocks.count * 5 + directoryDataBlocks.count
    }
}

public struct PFSDirectory: Sendable {
    public let indexBlock: PFSIndexBlock
    public let anodeBlock: PFSAnodeBlock
    public let directoryBlocks: [PFSDirectoryBlock]
    public let extentBlocks: [PFSExtentBlock]
    public let directoryDataBlocks: [PFSDirectoryDataBlock]
    public let entryCandidates: [PFSDirectoryEntryCandidate]
    public let structuredRecords: [PFSDirectoryBlockRecord]
    public let entries: [PFSDirectoryEntry]
    public let displayEntries: [PFSDisplayEntry]
}

public struct PFSDirectoryEntry: Sendable {
    public let name: String
    public var sourceKinds: [PFSDirectoryEntrySource]
    public let directoryBlockRecord: PFSDirectoryBlockRecord?
    public let kind: PFSDirectoryEntryKind
    public let itemIdentifier: String
    public let rawIdentifier: UInt16?
    public let rawSizeOrPointer: UInt32?
    public let rawFlags: UInt16?
    public let likelyObjectReference: UInt32?
    public let canonicalObjectReference: UInt32?
    public let isInfoFile: Bool
    public let baseName: String
    public let companionName: String?
}

public struct PFSDisplayEntry: Sendable {
    public let displayName: String
    public let primaryEntry: PFSDirectoryEntry
    public let companionInfoEntry: PFSDirectoryEntry?

    public var itemIdentifier: String {
        primaryEntry.itemIdentifier
    }

    public var kind: PFSDirectoryEntryKind {
        primaryEntry.kind
    }

    public var canonicalObjectReference: UInt32? {
        primaryEntry.canonicalObjectReference
    }

    public var hasCompanionInfo: Bool {
        companionInfoEntry != nil
    }
}

public enum PFSDirectoryEntrySource: String, Sendable {
    case directoryBlock
    case directoryDataBlock
}

public enum PFSDirectoryEntryKind: String, Sendable {
    case file
    case drawer
    case unknown
}

public struct PFSExtentBlock: Sendable {
    public let blockIndex: UInt32
    public let sequenceNumber: UInt32
    public let nodeNumber: UInt32
    public let firstPointer: UInt32
    public let secondPointer: UInt32
}
