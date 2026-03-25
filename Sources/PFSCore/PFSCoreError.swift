import Foundation

public enum PFSCoreError: LocalizedError, Sendable {
    case notARegularFile(URL)
    case unreadableMetadata(URL)
    case unsupportedFormat(String)
    case invalidBlock(String)
    case ioError(URL, underlying: Error)

    public var errorDescription: String? {
        switch self {
        case .notARegularFile(let url):
            return "Not a regular file: \(url.path)"
        case .unreadableMetadata(let url):
            return "Could not read metadata for \(url.path)"
        case .unsupportedFormat(let message):
            return message
        case .invalidBlock(let message):
            return message
        case .ioError(let url, let underlying):
            return "Could not read \(url.path): \(underlying.localizedDescription)"
        }
    }
}
