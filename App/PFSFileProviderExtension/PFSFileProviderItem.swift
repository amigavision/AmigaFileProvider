import FileProvider
import Foundation
import PFSCore
import UniformTypeIdentifiers

final class PFSFileProviderItem: NSObject, NSFileProviderItem {
    let entry: PFSDirectoryEntry?
    let isRoot: Bool

    init(entry: PFSDirectoryEntry?) {
        self.entry = entry
        self.isRoot = entry == nil
    }

    var itemIdentifier: NSFileProviderItemIdentifier {
        if isRoot {
            return NSFileProviderItemIdentifier.rootContainer
        }
        return NSFileProviderItemIdentifier(entry!.itemIdentifier)
    }

    var parentItemIdentifier: NSFileProviderItemIdentifier {
        NSFileProviderItemIdentifier.rootContainer
    }

    var filename: String {
        entry?.name ?? "Amiga"
    }

    var contentType: UTType {
        guard let entry else {
            return .folder
        }

        switch entry.kind {
        case .drawer:
            return .folder
        case .file, .unknown:
            if entry.name.hasSuffix(".info") {
                return .data
            }
            return .data
        }
    }

    var capabilities: NSFileProviderItemCapabilities {
        if isRoot {
            return [.allowsReading, .allowsContentEnumerating]
        }
        switch entry?.kind {
        case .drawer:
            return [.allowsReading, .allowsContentEnumerating]
        default:
            return [.allowsReading]
        }
    }

    var documentSize: NSNumber? {
        guard let value = entry?.rawSizeOrPointer else {
            return nil
        }
        return NSNumber(value: value)
    }

    var childItemCount: NSNumber? {
        entry?.kind == .drawer ? 0 : nil
    }

    var creationDate: Date? { nil }
    var contentModificationDate: Date? { nil }
}
