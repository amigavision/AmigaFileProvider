import Foundation
import PFSCore

@main
struct PFSCLI {
    static func main() {
        do {
            let arguments = CommandLine.arguments.dropFirst()
            guard let path = arguments.first else {
                FileHandle.standardError.write(Data("usage: pfscli <image.hdf>\n".utf8))
                Foundation.exit(64)
            }

            let image = try PFSImage.open(at: URL(fileURLWithPath: path))
            print("Opened \(image.url.path)")
            print("Size: \(image.size) bytes")

            let partitionTable = try image.readPartitionTable()
            print("RDB block: \(partitionTable.rigidDiskBlockIndex)")
            print("RDB block size: \(partitionTable.blockSize) bytes")

            if partitionTable.partitions.isEmpty {
                print("No partitions found.")
            } else {
                for partition in partitionTable.partitions {
                    let partitionImage = PFSPartitionImage(imageURL: image.url, partition: partition)
                    print(
                        """
                        Partition \(partition.name): \
                        DOS=\(partition.dosTypeString) \
                        cyl=\(partition.lowCylinder)-\(partition.highCylinder) \
                        firstBlock=\(partition.firstPhysicalBlock) \
                        blockCount=\(partition.physicalBlockCount)
                        """
                    )
                    do {
                        let volume = try partitionImage.inspectVolume()
                        let countsByKind = Dictionary(grouping: volume.metadataBlocks, by: \.kind)
                            .map { key, value in "\(key.rawValue)=\(value.count)" }
                            .sorted()
                            .joined(separator: ", ")
                        print("  Volume: \(volume.volumeName)")
                        print("  PFS boot=\(String(volume.bootSignature, radix: 16)) root=\(String(volume.rootSignature, radix: 16))")
                        print("  Metadata summary: \(countsByKind)")
                        if let bitmapIndex = volume.bitmapIndex {
                            print("  Bitmap index block: \(bitmapIndex.blockIndex) entries=\(bitmapIndex.bitmapBlockPointers.count)")
                        }
                        if let rootIndexBlock = volume.rootIndexBlock {
                            print("  Root index block: \(rootIndexBlock.blockIndex) anodeBlock=\(rootIndexBlock.rootAnodeBlock)")
                        }
                        if let rootRoute = volume.rootRoute {
                            print("  Root route score: \(rootRoute.score)")
                        }
                        if let rootDirectory = volume.rootDirectory {
                            print(
                                "  Root directory model: db=\(rootDirectory.directoryBlocks.map(\.blockIndex)) dd=\(rootDirectory.directoryDataBlocks.map(\.blockIndex)) ex=\(rootDirectory.extentBlocks.map(\.blockIndex))"
                            )
                        }
                        if let rootAnodeBlock = volume.rootAnodeBlock {
                            print(
                                "  Root anode block: \(rootAnodeBlock.blockIndex) dirBlock=\(rootAnodeBlock.rootDirectoryBlock) metadataLinks=\(rootAnodeBlock.metadataLinkedBlockPointers)"
                            )
                        }
                        if let rootDirectoryBlock = volume.rootDirectoryBlock {
                            print("  Root directory block: \(rootDirectoryBlock.blockIndex) entryCount=\(rootDirectoryBlock.entryCount)")
                        }
                        if !volume.rootStructuredRecords.isEmpty {
                            print("  Root structured records: \(volume.rootStructuredRecords.map(\.name).joined(separator: ", "))")
                        }
                        if let rootDirectoryExtensionBlock = volume.rootDirectoryExtensionBlock {
                            print(
                                "  Root directory extents: \(rootDirectoryExtensionBlock.blockIndex) -> [\(rootDirectoryExtensionBlock.firstPointer), \(rootDirectoryExtensionBlock.secondPointer)]"
                            )
                        }
                        if !volume.rootEntries.isEmpty {
                            let kindSummary = Dictionary(grouping: volume.rootEntries, by: \.kind)
                                .map { key, value in "\(key.rawValue)=\(value.count)" }
                                .sorted()
                                .joined(separator: ", ")
                            let sourceSummary = Dictionary(grouping: volume.rootEntries) { entry in
                                entry.directoryBlockRecord == nil ? "heuristic" : "structured"
                            }
                                .map { key, value in "\(key)=\(value.count)" }
                                .sorted()
                                .joined(separator: ", ")
                            print("  Root entry summary: \(kindSummary)")
                            print("  Root entry sources: \(sourceSummary)")
                            print("  Root entries:")
                            for entry in volume.rootEntries {
                                let rawSuffix = entry.rawIdentifier.map { String(format: "%04X", Int($0)) } ?? "----"
                                let pointerSuffix = entry.rawSizeOrPointer.map(String.init) ?? "-"
                                let objectRefSuffix = entry.likelyObjectReference.map(String.init) ?? "-"
                                let canonicalRefSuffix = entry.canonicalObjectReference.map(String.init) ?? "-"
                                let sourceLabel = entry.directoryBlockRecord == nil ? "heuristic" : "structured"
                                let companionSuffix = entry.companionName ?? "-"
                                print(
                                    "    \(entry.name) kind=\(entry.kind.rawValue) source=\(sourceLabel) rawId=\(rawSuffix) rawPtr=\(pointerSuffix) objectRef=\(objectRefSuffix) canonicalRef=\(canonicalRefSuffix) base=\(entry.baseName) companion=\(companionSuffix) itemId=\(entry.itemIdentifier)"
                                )
                            }
                            if let rootRoute = volume.rootRoute {
                                print("  Root route directories: \(rootRoute.directoryBlocks.map(\.blockIndex))")
                            }
                        } else if !volume.rootEntryCandidates.isEmpty {
                            let sampleNames = volume.rootEntryCandidates
                                .prefix(12)
                                .map(\.name)
                                .joined(separator: ", ")
                            print("  Root candidate entries: \(sampleNames)")
                        } else if !volume.directoryEntryCandidates.isEmpty {
                            let sampleNames = volume.directoryEntryCandidates
                                .prefix(12)
                                .map(\.name)
                                .joined(separator: ", ")
                            print("  Candidate entries: \(sampleNames)")
                        }
                    } catch {
                        print("  Parse error: \(error.localizedDescription)")
                    }
                }
            }
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            Foundation.exit(1)
        }
    }
}
