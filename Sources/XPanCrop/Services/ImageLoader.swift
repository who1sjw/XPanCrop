import Foundation
import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum SupportedImageFormats {
    static let rawExtensions: Set<String> = [
        "dng", "arw", "cr2", "cr3", "crw", "nef", "nrw",
        "raf", "orf", "rw2", "pef", "srw", "iiq",
        "3fr", "fff", "erf", "mos", "mrw", "rwl",
        "dcr", "kdc", "sr2", "srf", "x3f"
    ]

    static let standardExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif",
        "tif", "tiff", "webp", "bmp", "gif"
    ]

    static let allExtensions: Set<String> = rawExtensions.union(standardExtensions)

    static var allowedContentTypes: [UTType] {
        var types: [UTType] = [
            .image,
            .rawImage,
            .jpeg,
            .png,
            .tiff,
            .heic,
            .heif,
            .webP,
            .bmp
        ]
        for ext in rawExtensions {
            if let ut = UTType(filenameExtension: ext) {
                types.append(ut)
            }
        }
        return types
    }

    static func isSupported(url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if allExtensions.contains(ext) {
            return true
        }
        if let ut = UTType(filenameExtension: ext) {
            return ut.conforms(to: .image) || ut.conforms(to: .rawImage)
        }
        return false
    }

    static func isRAW(url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if rawExtensions.contains(ext) {
            return true
        }
        if let ut = UTType(filenameExtension: ext) {
            return ut.conforms(to: .rawImage)
        }
        return false
    }
}

enum ImageLoaderError: LocalizedError {
    case unsupportedFormat(String)
    case failedToDecode(String)

    var errorDescription: String? {
        let isZH = AppLanguage.initial == .zhHans
        switch self {
        case .unsupportedFormat(let name):
            return isZH ? "不支持的文件格式：\(name)" : "Unsupported file format: \(name)"
        case .failedToDecode(let name):
            return isZH ? "无法解码照片文件：\(name)" : "Failed to decode photo: \(name)"
        }
    }
}

final class ImageLoader {
    static let shared = ImageLoader()

    private let ciContext: CIContext

    private init() {
        self.ciContext = CIContext(options: [
            .highQualityDownsample: true
        ])
    }

    /// Loads a photo (RAW or standard) off the main thread, returning full metadata,
    /// a crisp display preview NSImage, and a filmstrip thumbnail.
    func loadPhoto(from url: URL, defaultPreset: AspectRatioPreset = .xpan) async throws -> PhotoItem {
        try await Task.detached(priority: .userInitiated) { [ciContext] in
            let fileName = url.lastPathComponent
            let ext = url.pathExtension.lowercased()
            guard SupportedImageFormats.isSupported(url: url) else {
                throw ImageLoaderError.unsupportedFormat(fileName)
            }

            let isRAW = SupportedImageFormats.isRAW(url: url)
            let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0

            // Load full-resolution upright CIImage lazily (without decoding all pixels yet)
            let ciImage = try ImagePipeline.loadFullResolutionCIImage(from: url, isRAW: isRAW)
            let fullExtent = ciImage.extent
            guard fullExtent.width >= 1, fullExtent.height >= 1 else {
                throw ImageLoaderError.failedToDecode(fileName)
            }
            let pixelSize = CGSize(width: fullExtent.width.rounded(), height: fullExtent.height.rounded())

            // Render high-res preview capped at 2600px on the long edge for smooth 60fps interaction
            let previewCG = try Self.renderScaledCGImage(from: ciImage, sourceURL: url, maxDimension: 2600, context: ciContext)
            let previewImage = NSImage(cgImage: previewCG, size: NSSize(width: previewCG.width, height: previewCG.height))

            // Render filmstrip thumbnail capped at 220px
            let thumbCG = try Self.renderScaledCGImage(from: ciImage, sourceURL: url, maxDimension: 220, context: ciContext)
            let thumbImage = NSImage(cgImage: thumbCG, size: NSSize(width: thumbCG.width, height: thumbCG.height))

            // Extract EXIF / TIFF metadata
            var metadata = Self.extractMetadata(
                from: url,
                fileName: fileName,
                ext: ext,
                isRAW: isRAW,
                pixelSize: pixelSize,
                fileSizeBytes: fileSize
            )
            if metadata.colorSpaceName == nil, let csName = previewCG.colorSpace?.name as String? {
                metadata.colorSpaceName = Self.humanReadableColorSpace(csName)
            }

            return PhotoItem(
                url: url,
                metadata: metadata,
                previewImage: previewImage,
                thumbnailImage: thumbImage,
                defaultPreset: defaultPreset
            )
        }.value
    }

    private static func renderScaledCGImage(
        from image: CIImage,
        sourceURL: URL,
        maxDimension: CGFloat,
        context: CIContext
    ) throws -> CGImage {
        let normalized = image.transformed(by: CGAffineTransform(translationX: -image.extent.origin.x, y: -image.extent.origin.y))
        let w = normalized.extent.width
        let h = normalized.extent.height
        let longest = max(w, h)
        let output: CIImage
        if longest > maxDimension {
            let scale = maxDimension / longest
            if let lanczos = CIFilter(name: "CILanczosScaleTransform") {
                lanczos.setValue(normalized, forKey: kCIInputImageKey)
                lanczos.setValue(scale, forKey: kCIInputScaleKey)
                lanczos.setValue(1.0, forKey: kCIInputAspectRatioKey)
                output = lanczos.outputImage ?? normalized.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            } else {
                output = normalized.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            }
        } else {
            output = normalized
        }

        let preferredColorSpace: CGColorSpace
        if let cs = image.colorSpace, cs.model == .rgb, cs.supportsOutput {
            preferredColorSpace = cs
        } else {
            preferredColorSpace = CGColorSpace(name: CGColorSpace.displayP3)
                ?? CGColorSpace(name: CGColorSpace.sRGB)
                ?? CGColorSpaceCreateDeviceRGB()
        }

        let extent = output.extent.integral
        if let cgImage = context.createCGImage(output, from: extent, format: .RGBA8, colorSpace: preferredColorSpace) {
            return cgImage
        }
        let fallbackCS = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        if let cgImage = context.createCGImage(output, from: extent, format: .RGBA8, colorSpace: fallbackCS) {
            return cgImage
        }
        // CoreGraphics / ImageIO thumbnail fallback (handles headless / non-Metal environments cleanly)
        if let cgThumb = ImagePipeline.loadOrientedCGImage(from: sourceURL, maxDimension: Int(maxDimension)) {
            return cgThumb
        }
        throw ImageLoaderError.failedToDecode("渲染预览失败")
    }

    private static func extractMetadata(
        from url: URL,
        fileName: String,
        ext: String,
        isRAW: Bool,
        pixelSize: CGSize,
        fileSizeBytes: Int64
    ) -> PhotoMetadata {
        let formatLabel: String
        if isRAW {
            formatLabel = "RAW (\(ext.uppercased()))"
        } else if ext == "jpeg" || ext == "jpg" {
            formatLabel = "JPEG"
        } else {
            formatLabel = ext.uppercased()
        }

        var metadata = PhotoMetadata(
            fileName: fileName,
            formatLabel: formatLabel,
            isRAW: isRAW,
            pixelSize: pixelSize,
            fileSizeBytes: fileSizeBytes
        )

        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return metadata
        }

        if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            let make = (tiff[kCGImagePropertyTIFFMake] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let model = (tiff[kCGImagePropertyTIFFModel] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let model = model, !model.isEmpty {
                if let make = make, !make.isEmpty, !model.localizedCaseInsensitiveContains(make) {
                    metadata.cameraModel = "\(make) \(model)"
                } else {
                    metadata.cameraModel = model
                }
            }
        }

        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] {
            if let lens = exif[kCGImagePropertyExifLensModel] as? String, !lens.isEmpty {
                metadata.lensModel = lens
            }
            if let fl = exif[kCGImagePropertyExifFocalLength] as? Double, fl > 0 {
                metadata.focalLength = String(format: "%.0fmm", fl)
            }
            if let fnum = exif[kCGImagePropertyExifFNumber] as? Double, fnum > 0 {
                let fmt = fnum.truncatingRemainder(dividingBy: 1) == 0 ? "f/%.0f" : "f/%.1f"
                metadata.aperture = String(format: fmt, fnum)
            }
            if let exp = exif[kCGImagePropertyExifExposureTime] as? Double, exp > 0 {
                if exp < 1.0 {
                    let denom = Int((1.0 / exp).rounded())
                    metadata.shutterSpeed = "1/\(max(1, denom))s"
                } else {
                    metadata.shutterSpeed = String(format: "%.1fs", exp)
                }
            }
            if let isos = exif[kCGImagePropertyExifISOSpeedRatings] as? [Int], let iso = isos.first {
                metadata.iso = "ISO \(iso)"
            }
        }

        if let profile = props[kCGImagePropertyProfileName] as? String, !profile.isEmpty {
            metadata.colorSpaceName = Self.humanReadableColorSpace(profile)
        }

        return metadata
    }

    private static func humanReadableColorSpace(_ raw: String) -> String {
        if raw.localizedCaseInsensitiveContains("Display P3") || raw.contains("displayP3") {
            return "Display P3"
        }
        if raw.localizedCaseInsensitiveContains("Adobe") {
            return "Adobe RGB"
        }
        if raw.localizedCaseInsensitiveContains("sRGB") {
            return "sRGB"
        }
        if raw.localizedCaseInsensitiveContains("ProPhoto") || raw.localizedCaseInsensitiveContains("ROMM") {
            return "ProPhoto RGB"
        }
        return raw
    }
}
