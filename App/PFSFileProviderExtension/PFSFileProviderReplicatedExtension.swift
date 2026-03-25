import FileProvider
import Foundation

final class PFSFileProviderReplicatedExtension: NSObject, NSFileProviderReplicatedExtension {
    private let domain: NSFileProviderDomain

    required init(domain: NSFileProviderDomain) {
        self.domain = domain
        super.init()
    }

    func invalidate() {}

    func item(for identifier: NSFileProviderItemIdentifier, request: NSFileProviderRequest, completionHandler: @escaping (NSFileProviderItem?, Error?) -> Void) -> Progress {
        let progress = Progress(totalUnitCount: 1)

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                if identifier == .rootContainer {
                    completionHandler(PFSFileProviderItem(entry: nil), nil)
                    return
                }

                let snapshot = try PFSFileProviderSnapshot.load()
                guard let entry = snapshot.rootEntries.first(where: { $0.itemIdentifier == identifier.rawValue }) else {
                    completionHandler(nil, NSFileProviderError(.noSuchItem))
                    return
                }

                completionHandler(PFSFileProviderItem(entry: entry), nil)
            } catch {
                completionHandler(nil, error)
            }
        }

        return progress
    }

    func fetchContents(
        for itemIdentifier: NSFileProviderItemIdentifier,
        version requestedVersion: NSFileProviderItemVersion?,
        request: NSFileProviderRequest,
        completionHandler: @escaping (URL?, NSFileProviderItem?, Error?) -> Void
    ) -> Progress {
        let progress = Progress(totalUnitCount: 1)
        completionHandler(nil, nil, NSFileProviderError(.serverUnreachable))
        return progress
    }

    func enumerator(for containerItemIdentifier: NSFileProviderItemIdentifier, request: NSFileProviderRequest) throws -> NSFileProviderEnumerator {
        PFSFileProviderEnumerator(containerItemIdentifier: containerItemIdentifier) {
            try PFSFileProviderSnapshot.load()
        }
    }
}
