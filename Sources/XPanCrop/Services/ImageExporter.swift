import Foundation
import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum ImageExportError: LocalizedError {
    case loadFailed(String)
    case renderFailed
    case destinationFailed(String)
    case writeFailed(String)

    var errorDescription: String? {
        let isZH = AppLanguage.initial == .zhHans
        switch self {
        case .loadFailed(let msg):
            return isZH ? "读取原图失败：\(msg)" : "Failed to read original photo: \(msg)"
        case .renderFailed:
            return isZH ? "渲染裁切图像失败" : "Failed to render cropped image"
        case .destinationFailed(let path):
            return isZH ? "无法创建目标文件：\(path)" : "Failed to create destination file: \(path)"
        case .writeFailed(let path):
            return isZH ? "写入文件失败：\(path)" : "Failed to write output file: \(path)"
        }
    }
}

struct ExportOptions {
    var format: ExportFormat = .jpeg
    var quality: Double = 0.95
    var preserveMetadata: Bool = true
}

enum ImagePipeline {
    /// Loads the full-resolution upright CIImage from disk (using CIRAWFilter for RAW files,
    /// falling back gracefully to CIImage / CGImageSource).
    static func loadFullResolutionCIImage(from url: URL, isRAW: Bool) throws -> CIImage {
        if isRAW {
            if let rawFilter = CIRAWFilter(imageURL: url) {
                rawFilter.isDraftModeEnabled = false
                if let output = rawFilter.outputImage, output.extent.width > 0, output.extent.height > 0 {
                    return normalizeOrigin(output)
                }
            }
        }

        if let ciImage = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]),
           ciImage.extent.width > 0, ciImage.extent.height > 0 {
            return normalizeOrigin(ciImage)
        }

        // Fallback via CGImageSource
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ImageExportError.loadFailed(url.lastPathComponent)
        }
        var ci = CIImage(cgImage: cgImage)
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let orient = props[kCGImagePropertyOrientation] as? UInt32,
           orient != 1 {
            ci = ci.oriented(forExifOrientation: Int32(orient))
        }
        return normalizeOrigin(ci)
    }

    /// Applies 90° clockwise rotations, horizontal flip, fine horizon straightening (with auto-inscribe zoom),
    /// crop rectangle, and optional matte border to a full-resolution upright CIImage.
    static func renderCroppedCIImage(from sourceImage: CIImage, cropState: CropState) -> CIImage {
        var image = normalizeOrigin(sourceImage)
        let originalSize = image.extent.size

        // 1. 90-degree clockwise turns (in CoreImage Y-up, clockwise is negative radians)
        let turns = ((cropState.quarterTurns % 4) + 4) % 4
        if turns != 0 {
            let angle = -CGFloat(turns) * (.pi / 2.0)
            image = normalizeOrigin(image.transformed(by: CGAffineTransform(rotationAngle: angle)))
        }

        // 2. Horizontal flip
        if cropState.flipHorizontal {
            image = normalizeOrigin(image.transformed(by: CGAffineTransform(scaleX: -1, y: 1)))
        }

        let orientedSize = image.extent.size

        // 3. Fine straightening rotation (clockwise positive degrees) with auto-inscribe scale so no empty corners show
        if abs(cropState.straightenDegrees) > 0.001 {
            let scale = CropMath.straightenInscribeScale(degrees: cropState.straightenDegrees, imageSize: orientedSize)
            let rad = -CGFloat(cropState.straightenDegrees) * .pi / 180.0
            let cx = orientedSize.width * 0.5
            let cy = orientedSize.height * 0.5

            var transform = CGAffineTransform.identity
            transform = transform.translatedBy(x: cx, y: cy)
            transform = transform.rotated(by: rad)
            transform = transform.scaledBy(x: scale, y: scale)
            transform = transform.translatedBy(x: -cx, y: -cy)

            image = image.transformed(by: transform)
                .cropped(to: CGRect(origin: .zero, size: orientedSize))
        }

        // 4. Crop in pixel space (convert top-left Y to CoreImage bottom-left Y)
        let cropPx = cropState.pixelRect(for: originalSize)
        let ciY = orientedSize.height - cropPx.origin.y - cropPx.height
        let ciCropRect = CGRect(
            x: max(0, min(orientedSize.width - 1, cropPx.origin.x)),
            y: max(0, min(orientedSize.height - 1, ciY)),
            width: max(1, min(orientedSize.width, cropPx.width)),
            height: max(1, min(orientedSize.height, cropPx.height))
        ).integral

        var cropped = normalizeOrigin(image.cropped(to: ciCropRect))

        // 5. Optional gallery/darkroom matte border
        if cropState.borderStyle != .none {
            let contentSize = cropped.extent.size
            let pad = max(24.0, (min(contentSize.width, contentSize.height) * 0.06).rounded())
            let totalRect = CGRect(
                x: 0,
                y: 0,
                width: contentSize.width + pad * 2,
                height: contentSize.height + pad * 2
            )
            let bgColor: CIColor = (cropState.borderStyle == .blackMatte)
                ? CIColor(red: 0.05, green: 0.05, blue: 0.055, alpha: 1.0)
                : CIColor(red: 0.97, green: 0.97, blue: 0.96, alpha: 1.0)
            let bg = CIImage(color: bgColor).cropped(to: totalRect)
            let placed = cropped.transformed(by: CGAffineTransform(translationX: pad, y: pad))
            cropped = placed.composited(over: bg).cropped(to: totalRect)
        }

        return cropped
    }

    private static func normalizeOrigin(_ image: CIImage) -> CIImage {
        let origin = image.extent.origin
        if abs(origin.x) < 0.0001 && abs(origin.y) < 0.0001 {
            return image
        }
        return image.transformed(by: CGAffineTransform(translationX: -origin.x, y: -origin.y))
    }

    // MARK: - CoreGraphics / ImageIO Fallback Pipeline

    /// Loads an EXIF-oriented upright CGImage directly via ImageIO (supports RAW & standard formats).
    static func loadOrientedCGImage(from url: URL, maxDimension: Int? = nil) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        if let maxDim = maxDimension {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxDim
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }

        guard let rawCG = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (props?[kCGImagePropertyOrientation] as? Int) ?? 1
        return applyEXIFOrientation(orientation, to: rawCG)
    }

    /// Renders the exact same transform + crop + optional matte border using CoreGraphics
    /// as a deterministic fallback if CoreImage Metal/GPU rendering is unavailable.
    static func renderCroppedCGImageFallback(from url: URL, cropState: CropState, bitsPerComponent: Int = 8) -> CGImage? {
        guard let upright = loadOrientedCGImage(from: url, maxDimension: nil) else { return nil }
        let origSize = CGSize(width: upright.width, height: upright.height)
        let orientedSize = cropState.orientedSize(for: origSize)
        let outW = max(1, Int(orientedSize.width.rounded()))
        let outH = max(1, Int(orientedSize.height.rounded()))

        let colorSpace = (upright.colorSpace?.model == .rgb && upright.colorSpace?.supportsOutput == true)
            ? upright.colorSpace!
            : (CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB())

        let bitmapInfo: UInt32 = (bitsPerComponent == 16)
            ? (CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue)
            : CGImageAlphaInfo.premultipliedLast.rawValue

        guard let ctx = CGContext(
            data: nil,
            width: outW,
            height: outH,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }

        ctx.interpolationQuality = .high
        ctx.translateBy(x: CGFloat(outW) * 0.5, y: CGFloat(outH) * 0.5)

        // Apply transforms in reverse order for CGContext CTM so effective order matches CoreImage:
        // 1. quarterTurns -> 2. flipHorizontal -> 3. straighten + inscribeScale
        if abs(cropState.straightenDegrees) > 0.001 {
            let scale = CropMath.straightenInscribeScale(degrees: cropState.straightenDegrees, imageSize: orientedSize)
            ctx.scaleBy(x: scale, y: scale)
            ctx.rotate(by: -CGFloat(cropState.straightenDegrees) * .pi / 180.0)
        }
        if cropState.flipHorizontal {
            ctx.scaleBy(x: -1, y: 1)
        }
        let turns = ((cropState.quarterTurns % 4) + 4) % 4
        if turns != 0 {
            ctx.rotate(by: -CGFloat(turns) * (.pi / 2.0))
        }

        ctx.draw(upright, in: CGRect(x: -origSize.width * 0.5, y: -origSize.height * 0.5, width: origSize.width, height: origSize.height))

        guard let transformedCG = ctx.makeImage() else { return nil }

        // Crop using top-left coordinates (CGImage.cropping(to:) uses top-left origin!)
        let cropPx = cropState.pixelRect(for: origSize).integral
        guard var croppedCG = transformedCG.cropping(to: cropPx) else { return nil }

        // Optional gallery / darkroom matte border
        if cropState.borderStyle != .none {
            let cw = croppedCG.width
            let ch = croppedCG.height
            let pad = max(24, Int((Double(min(cw, ch)) * 0.06).rounded()))
            let totalW = cw + pad * 2
            let totalH = ch + pad * 2
            if let mCtx = CGContext(
                data: nil,
                width: totalW,
                height: totalH,
                bitsPerComponent: bitsPerComponent,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                if cropState.borderStyle == .blackMatte {
                    mCtx.setFillColor(red: 0.05, green: 0.05, blue: 0.055, alpha: 1.0)
                } else {
                    mCtx.setFillColor(red: 0.97, green: 0.97, blue: 0.96, alpha: 1.0)
                }
                mCtx.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))
                mCtx.draw(croppedCG, in: CGRect(x: pad, y: pad, width: cw, height: ch))
                if let bordered = mCtx.makeImage() {
                    croppedCG = bordered
                }
            }
        }

        return croppedCG
    }

    private static func applyEXIFOrientation(_ orientation: Int, to cgImage: CGImage) -> CGImage {
        if orientation == 1 { return cgImage }
        let w = cgImage.width
        let h = cgImage.height
        let swapAxes = (orientation >= 5 && orientation <= 8)
        let outW = swapAxes ? h : w
        let outH = swapAxes ? w : h
        let cs = (cgImage.colorSpace?.model == .rgb && cgImage.colorSpace?.supportsOutput == true)
            ? cgImage.colorSpace!
            : (CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB())
        guard let ctx = CGContext(
            data: nil,
            width: outW,
            height: outH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return cgImage }

        ctx.translateBy(x: CGFloat(outW) * 0.5, y: CGFloat(outH) * 0.5)
        switch orientation {
        case 2: ctx.scaleBy(x: -1, y: 1)
        case 3: ctx.rotate(by: .pi)
        case 4: ctx.scaleBy(x: 1, y: -1)
        case 5: ctx.scaleBy(x: -1, y: 1); ctx.rotate(by: -.pi / 2)
        case 6: ctx.rotate(by: -.pi / 2)
        case 7: ctx.scaleBy(x: -1, y: 1); ctx.rotate(by: .pi / 2)
        case 8: ctx.rotate(by: .pi / 2)
        default: break
        }
        ctx.draw(cgImage, in: CGRect(x: -CGFloat(w) * 0.5, y: -CGFloat(h) * 0.5, width: CGFloat(w), height: CGFloat(h)))
        return ctx.makeImage() ?? cgImage
    }
}

final class ImageExporter {
    static let shared = ImageExporter()

    private let ciContext: CIContext

    private init() {
        self.ciContext = CIContext(options: [
            .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3) ?? CGColorSpaceCreateDeviceRGB()
        ])
    }

    /// Exports a full-resolution cropped image to the specified destination URL, preserving color space and EXIF metadata.
    func export(
        sourceURL: URL,
        isRAW: Bool,
        cropState: CropState,
        to destinationURL: URL,
        options: ExportOptions
    ) async throws -> CGSize {
        try await Task.detached(priority: .userInitiated) { [ciContext] in
            let fullImage = try ImagePipeline.loadFullResolutionCIImage(from: sourceURL, isRAW: isRAW)
            let cropped = ImagePipeline.renderCroppedCIImage(from: fullImage, cropState: cropState)
            let extent = cropped.extent.integral

            let targetColorSpace = Self.resolveExportColorSpace(from: fullImage)
            let pixelFormat: CIFormat = (options.format == .tiff) ? .RGBA16 : .RGBA8

            let renderedCG: CGImage?
            if let cg = ciContext.createCGImage(cropped, from: extent, format: pixelFormat, colorSpace: targetColorSpace) {
                renderedCG = cg
            } else {
                let bits = (options.format == .tiff) ? 16 : 8
                renderedCG = ImagePipeline.renderCroppedCGImageFallback(from: sourceURL, cropState: cropState, bitsPerComponent: bits)
            }

            guard let cgImage = renderedCG else {
                throw ImageExportError.renderFailed
            }

            let utType: UTType
            switch options.format {
            case .jpeg: utType = .jpeg
            case .png: utType = .png
            case .tiff: utType = .tiff
            case .heic: utType = .heic
            }

            guard let destination = CGImageDestinationCreateWithURL(
                destinationURL as CFURL,
                utType.identifier as CFString,
                1,
                nil
            ) else {
                throw ImageExportError.destinationFailed(destinationURL.path)
            }

            var destProperties: [CFString: Any] = [:]

            // Copy EXIF / GPS / IPTC metadata if requested, normalizing orientation to 1
            if options.preserveMetadata,
               let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
               var srcProps = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
                srcProps.removeValue(forKey: kCGImagePropertyPixelWidth)
                srcProps.removeValue(forKey: kCGImagePropertyPixelHeight)
                srcProps[kCGImagePropertyOrientation] = 1
                if var tiff = srcProps[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                    tiff[kCGImagePropertyTIFFOrientation] = 1
                    tiff[kCGImagePropertyTIFFSoftware] = "XPanCrop"
                    srcProps[kCGImagePropertyTIFFDictionary] = tiff
                }
                if var exif = srcProps[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                    exif[kCGImagePropertyExifPixelXDimension] = cgImage.width
                    exif[kCGImagePropertyExifPixelYDimension] = cgImage.height
                    srcProps[kCGImagePropertyExifDictionary] = exif
                }
                // Remove raw-specific dictionaries that can confuse JPEG/PNG encoders
                srcProps.removeValue(forKey: "{raw}" as CFString)
                srcProps.removeValue(forKey: "{DNG}" as CFString)
                destProperties = srcProps
            }

            destProperties[kCGImagePropertyOrientation] = 1
            if options.format.supportsQuality {
                destProperties[kCGImageDestinationLossyCompressionQuality] = options.quality
            }
            if options.format == .tiff {
                var tiffDict = (destProperties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]) ?? [:]
                tiffDict[kCGImagePropertyTIFFCompression] = 5 // LZW lossless compression
                destProperties[kCGImagePropertyTIFFDictionary] = tiffDict
            }

            CGImageDestinationAddImage(destination, cgImage, destProperties as CFDictionary)
            guard CGImageDestinationFinalize(destination) else {
                throw ImageExportError.writeFailed(destinationURL.path)
            }

            return CGSize(width: cgImage.width, height: cgImage.height)
        }.value
    }

    static func suggestedFilename(for sourceURL: URL, preset: AspectRatioPreset, format: ExportFormat) -> String {
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let suffix: String
        switch preset {
        case .xpan: suffix = "_xpan"
        case .xpanVertical: suffix = "_xpan_v"
        case .cinemascope: suffix = "_239"
        case .ultraWide21x9: suffix = "_21x9"
        case .wide16x9: suffix = "_16x9"
        case .classic3x2: suffix = "_3x2"
        case .free: suffix = "_crop"
        }
        return "\(baseName)\(suffix).\(format.fileExtension)"
    }

    private static func resolveExportColorSpace(from image: CIImage) -> CGColorSpace {
        if let cs = image.colorSpace, cs.model == .rgb, cs.supportsOutput {
            return cs
        }
        return CGColorSpace(name: CGColorSpace.displayP3)
            ?? CGColorSpace(name: CGColorSpace.sRGB)
            ?? CGColorSpaceCreateDeviceRGB()
    }
}
