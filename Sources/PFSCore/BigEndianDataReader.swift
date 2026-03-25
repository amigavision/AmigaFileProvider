import Foundation

public struct BigEndianDataReader: Sendable {
    private let data: Data

    public init(data: Data) {
        self.data = data
    }

    public var count: Int {
        data.count
    }

    public func readUInt8(at offset: Int) throws -> UInt8 {
        guard offset >= 0, offset < data.count else {
            throw PFSCoreError.unsupportedFormat("Unexpected EOF while reading UInt8 at offset \(offset)")
        }

        return data[offset]
    }

    public func readUInt16(at offset: Int) throws -> UInt16 {
        let range = offset..<(offset + 2)
        guard offset >= 0, range.upperBound <= data.count else {
            throw PFSCoreError.unsupportedFormat("Unexpected EOF while reading UInt16 at offset \(offset)")
        }

        return data[range].reduce(0) { partial, byte in
            (partial << 8) | UInt16(byte)
        }
    }

    public func readUInt32(at offset: Int) throws -> UInt32 {
        let range = offset..<(offset + 4)
        guard range.upperBound <= data.count else {
            throw PFSCoreError.unsupportedFormat("Unexpected EOF while reading UInt32 at offset \(offset)")
        }

        return data[range].reduce(0) { partial, byte in
            (partial << 8) | UInt32(byte)
        }
    }

    public func readData(at offset: Int, count: Int) throws -> Data {
        let range = offset..<(offset + count)
        guard offset >= 0, count >= 0, range.upperBound <= data.count else {
            throw PFSCoreError.unsupportedFormat("Unexpected EOF while reading \(count) bytes at offset \(offset)")
        }

        return data.subdata(in: range)
    }
}
