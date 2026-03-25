import FileProvider
import Foundation

final class PFSFileProviderEnumerator: NSObject, NSFileProviderEnumerator {
    private let containerItemIdentifier: NSFileProviderItemIdentifier
    private let snapshotLoader: () throws -> PFSFileProviderSnapshot

    init(
        containerItemIdentifier: NSFileProviderItemIdentifier,
        snapshotLoader: @escaping () throws -> PFSFileProviderSnapshot
    ) {
        self.containerItemIdentifier = containerItemIdentifier
        self.snapshotLoader = snapshotLoader
    }

    func invalidate() {}

    func enumerateItems(for observer: NSFileProviderEnumerationObserver, startingAt page: NSFileProviderPage) {
        do {
            let snapshot = try snapshotLoader()
            let items: [NSFileProviderItem]

            if containerItemIdentifier == .rootContainer {
                items = snapshot.rootEntries.map(PFSFileProviderItem.init(entry:))
            } else {
                items = []
            }

            observer.didEnumerate(items)
            observer.finishEnumerating(upTo: nil)
        } catch {
            observer.finishEnumeratingWithError(error)
        }
    }

    func enumerateChanges(for observer: NSFileProviderChangeObserver, from syncAnchor: NSFileProviderSyncAnchor) {
        observer.finishEnumeratingChanges(upTo: Data(), moreComing: false)
    }

    func currentSyncAnchor(completionHandler: @escaping (NSFileProviderSyncAnchor?) -> Void) {
        completionHandler(Data())
    }
}
