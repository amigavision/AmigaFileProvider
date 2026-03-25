import Foundation
import PFSCore

struct PFSFileProviderSnapshot {
    let imageURL: URL
    let partitionName: String
    let volumeName: String
    let rootEntries: [PFSDirectoryEntry]

    static func load() throws -> PFSFileProviderSnapshot {
        let store = PFSBookmarkStore()
        let imageURL = try store.resolveImageURL()
        let accessGranted = imageURL.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                imageURL.stopAccessingSecurityScopedResource()
            }
        }

        let image = try PFSImage.open(at: imageURL)
        let volume: PFSVolume
        if let partitionName = store.selectedPartitionName() {
            volume = try image.inspectVolume(named: partitionName)
        } else {
            guard let firstVolume = try image.inspectVolumes().first else {
                throw PFSBookmarkStoreError.missingBookmark
            }
            volume = firstVolume
        }

        return PFSFileProviderSnapshot(
            imageURL: imageURL,
            partitionName: volume.partitionName,
            volumeName: volume.volumeName,
            rootEntries: volume.rootEntries
        )
    }
}
