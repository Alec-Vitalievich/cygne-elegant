import Foundation
import UIKit
import ImageIO

enum CueImageError: LocalizedError {
    case invalidImage, tooLarge, unavailable
    var errorDescription: String? {
        switch self {
        case .invalidImage: return "This link did not return a supported image. Use the image’s direct https address, or choose a photo from your library."
        case .tooLarge: return "Choose an image smaller than 8 MB."
        case .unavailable: return "The online image could not be loaded. Check your connection or open its original page."
        }
    }
}

enum CueImageImporter {
    static func jpeg(from data: Data) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { throw CueImageError.invalidImage }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.8), jpeg.count <= 2_000_000 else { throw CueImageError.invalidImage }
        return jpeg
    }

    /// When the camera took it. Screenshots and shared pictures often don’t say.
    static func dateTaken(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return format.date(from: text)
    }

    static func download(_ url: URL) async throws -> Data {
        guard url.scheme?.lowercased() == "https" else { throw CueImageError.invalidImage }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw CueImageError.unavailable }
        let maximum = 8_000_000
        guard response.expectedContentLength <= Int64(maximum) else { throw CueImageError.tooLarge }
        if let mime = response.mimeType, !mime.hasPrefix("image/") && mime != "application/octet-stream" { throw CueImageError.invalidImage }
        var data = Data()
        data.reserveCapacity(min(maximum, max(0, Int(response.expectedContentLength))))
        for try await byte in bytes {
            guard data.count < maximum else { throw CueImageError.tooLarge }
            data.append(byte)
            if data.count.isMultiple(of: 65_536) { try Task.checkCancellation(); await Task.yield() }
        }
        try Task.checkCancellation()
        return try jpeg(from: data)
    }
}
