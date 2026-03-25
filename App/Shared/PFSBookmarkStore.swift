import Foundation
import PFSCore

enum PFSBookmarkStoreError: LocalizedError {
    case missingBookmark
    case unreadableDefaults
    case unresolvedBookmark

    var errorDescription: String? {
        switch self {
        case .missingBookmark:
            return "No HDF bookmark has been configured yet."
        case .unreadableDefaults:
            return "Unable to access the shared app-group defaults."
        case .unresolvedBookmark:
            return "The stored HDF bookmark could not be resolved."
        }
    }
}

struct PFSBookmarkStore {
    private let defaults: UserDefaults?

    init() {
        self.defaults = UserDefaults(suiteName: PFSAppConfiguration.appGroupIdentifier)
    }

    func saveImageBookmark(url: URL, partitionName: String?) throws {
        guard let defaults else {
            throw PFSBookmarkStoreError.unreadableDefaults
        }

        let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults.set(bookmark, forKey: PFSAppConfiguration.selectedImageBookmarkKey)
        defaults.set(partitionName, forKey: PFSAppConfiguration.selectedPartitionNameKey)
    }

    func resolveImageURL() throws -> URL {
        guard let defaults else {
            throw PFSBookmarkStoreError.unreadableDefaults
        }
        guard let data = defaults.data(forKey: PFSAppConfiguration.selectedImageBookmarkKey) else {
            throw PFSBookmarkStoreError.missingBookmark
        }

        var isStale = false
        let url = try URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope, .withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        if isStale {
            throw PFSBookmarkStoreError.unresolvedBookmark
        }
        return url
    }

    func selectedPartitionName() -> String? {
        defaults?.string(forKey: PFSAppConfiguration.selectedPartitionNameKey)
    }
}
