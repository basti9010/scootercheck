import Foundation
import zlib

/// Minimal STORE-only ZIP writer (compression method 0).
/// Used for investigation export packages — no third-party dependency.
enum MinimalZipWriter {
    enum Error: Swift.Error, LocalizedError {
        case emptyArchive
        case invalidEntryName(String)

        var errorDescription: String? {
            switch self {
            case .emptyArchive:
                return "ZIP-Archiv ohne Dateien."
            case .invalidEntryName(let name):
                return "Ungültiger ZIP-Eintragsname: \(name)"
            }
        }
    }

    /// Builds a ZIP from `(relativePath, payload)` pairs. Paths use `/` separators.
    static func build(_ files: [(String, Data)]) throws -> Data {
        guard !files.isEmpty else { throw Error.emptyArchive }
        var out = Data()
        var central = Data()
        var offsets: [UInt32] = []

        for (name, payload) in files {
            let normalized = name.replacingOccurrences(of: "\\", with: "/")
            guard !normalized.isEmpty, !normalized.hasPrefix("/"), !normalized.contains("..") else {
                throw Error.invalidEntryName(name)
            }
            let nameData = Data(normalized.utf8)
            offsets.append(UInt32(out.count))

            var local = Data()
            local.append(contentsOf: u32(0x0403_4B50))
            local.append(contentsOf: u16(20))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u16(0)) // STORE
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u32(crc32(payload)))
            local.append(contentsOf: u32(UInt32(payload.count)))
            local.append(contentsOf: u32(UInt32(payload.count)))
            local.append(contentsOf: u16(UInt16(nameData.count)))
            local.append(contentsOf: u16(0))
            local.append(nameData)
            local.append(payload)
            out.append(local)

            var cen = Data()
            cen.append(contentsOf: u32(0x0201_4B50))
            cen.append(contentsOf: u16(20))
            cen.append(contentsOf: u16(20))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u16(0)) // STORE
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u32(crc32(payload)))
            cen.append(contentsOf: u32(UInt32(payload.count)))
            cen.append(contentsOf: u32(UInt32(payload.count)))
            cen.append(contentsOf: u16(UInt16(nameData.count)))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u16(0))
            cen.append(contentsOf: u32(0))
            cen.append(contentsOf: u32(offsets.last!))
            cen.append(nameData)
            central.append(cen)
        }

        let centralOffset = UInt32(out.count)
        out.append(central)
        var eocd = Data()
        eocd.append(contentsOf: u32(0x0605_4B50))
        eocd.append(contentsOf: u16(0))
        eocd.append(contentsOf: u16(0))
        eocd.append(contentsOf: u16(UInt16(files.count)))
        eocd.append(contentsOf: u16(UInt16(files.count)))
        eocd.append(contentsOf: u32(UInt32(central.count)))
        eocd.append(contentsOf: u32(centralOffset))
        eocd.append(contentsOf: u16(0))
        out.append(eocd)
        return out
    }

    private static func u16(_ v: UInt16) -> [UInt8] {
        [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)]
    }

    private static func u32(_ v: UInt32) -> [UInt8] {
        [
            UInt8(v & 0xFF),
            UInt8((v >> 8) & 0xFF),
            UInt8((v >> 16) & 0xFF),
            UInt8((v >> 24) & 0xFF)
        ]
    }

    private static func crc32(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { buf in
            let ptr = buf.bindMemory(to: UInt8.self).baseAddress
            return UInt32(zlib.crc32(0, ptr, uInt(data.count)))
        }
    }
}
