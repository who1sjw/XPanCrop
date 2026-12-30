import Foundation
import Testing
import CoreImage
import ImageIO
import UniformTypeIdentifiers
@testable import XPanCrop

@Suite("XPanCrop 核心裁切与导出测试")
struct CropMathTests {

    @Test("3:2 全画幅照片默认套用 XPan 65:24 比例")
    func xpanDefaultRectFor3x2Photo() {
        let size = CGSize(width: 6000, height: 4000)
        let rect = CropState.defaultRect(for: size, preset: .xpan)
        let state = CropState(normalizedRect: rect, preset: .xpan)
        let px = state.pixelRect(for: size)

        #expect(abs(px.width - 6000) <= 1.0)
        #expect(abs(px.height - 2215) <= 1.0)
        #expect(abs((px.width / px.height) - (65.0 / 24.0)) < 0.005)
        #expect(abs(rect.midX - 0.5) < 0.0001)
        #expect(abs(rect.midY - 0.5) < 0.0001)
    }

    @Test("XPan 24:65 竖构图默认裁切尺寸")
    func xpanVerticalDefaultRect() {
        let size = CGSize(width: 6000, height: 4000)
        let rect = CropState.defaultRect(for: size, preset: .xpanVertical)
        let state = CropState(normalizedRect: rect, preset: .xpanVertical)
        let px = state.pixelRect(for: size)

        #expect(abs(px.height - 4000) <= 1.0)
        #expect(abs(px.width - 1477) <= 1.0)
        #expect(abs((px.width / px.height) - (24.0 / 65.0)) < 0.005)
    }

    @Test("8 个控制点缩放均严格锁定 XPan 65:24 且不越界")
    func resizeHandlesLockXPanRatioAndClampBounds() {
        let size = CGSize(width: 3900, height: 2600)
        let xpanRatio: CGFloat = 65.0 / 24.0
        let start = CGRect(
            x: 0.15,
            y: 0.25,
            width: 0.6,
            height: (0.6 * size.width / xpanRatio) / size.height
        )

        let deltas: [CGSize] = [
            CGSize(width: 0.12, height: 0.08),
            CGSize(width: -0.15, height: -0.1),
            CGSize(width: 0.8, height: 0.8),
            CGSize(width: -0.8, height: -0.8)
        ]

        for handle in CropHandle.allCases {
            for delta in deltas {
                let updated = CropMath.resizedRect(
                    from: start,
                    handle: handle,
                    deltaNormalized: delta,
                    imageSize: size,
                    lockedRatio: xpanRatio
                )

                #expect(updated.minX >= -0.0001)
                #expect(updated.minY >= -0.0001)
                #expect(updated.maxX <= 1.0001)
                #expect(updated.maxY <= 1.0001)

                let pxW = updated.width * size.width
                let pxH = updated.height * size.height
                #expect(pxW > 20)
                #expect(pxH > 20)
                #expect(abs((pxW / pxH) - xpanRatio) < 0.01)
            }
        }
    }

    @Test("主流 JPG 与相机 RAW 格式识别")
    func supportedFormatsDetection() {
        let rawSamples = [
            "DSC0001.ARW", "IMG_1234.CR3", "IMG_0001.CR2", "DSC_9999.NEF",
            "DSCF1234.RAF", "L100001.DNG", "B0001.3FR", "P100.RW2", "P200.ORF"
        ]
        for name in rawSamples {
            let url = URL(fileURLWithPath: "/tmp/\(name)")
            #expect(SupportedImageFormats.isSupported(url: url))
            #expect(SupportedImageFormats.isRAW(url: url))
        }

        let standardSamples = ["photo.jpg", "photo.JPEG", "photo.heic", "photo.png", "photo.tiff", "photo.webp"]
        for name in standardSamples {
            let url = URL(fileURLWithPath: "/tmp/\(name)")
            #expect(SupportedImageFormats.isSupported(url: url))
            #expect(!SupportedImageFormats.isRAW(url: url))
        }
    }

    @Test("端到端加载、XPan 裁切、坐标系像素精度、旋转翻转与多格式导出")
    func endToEndXPanCropAndQuadrantColorAccuracy() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("XPanCropTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // 1300 x 800 four-quadrant image:
        // Top-Left: Red, Top-Right: Green, Bottom-Left: Blue, Bottom-Right: Yellow
        let sourceURL = tempDir.appendingPathComponent("quadrants.jpg")
        try writeQuadrantJPEG(width: 1300, height: 800, orientation: 1, to: sourceURL)

        // 1. Load via ImageLoader
        let item = try await ImageLoader.shared.loadPhoto(from: sourceURL, defaultPreset: .xpan)
        #expect(abs(item.metadata.pixelSize.width - 1300) <= 1)
        #expect(abs(item.metadata.pixelSize.height - 800) <= 1)

        // 2. Default XPan 65:24 crop -> exact 1300 x 480
        let xpanOutURL = tempDir.appendingPathComponent("out_xpan.jpg")
        let xpanOutSize = try await ImageExporter.shared.export(
            sourceURL: sourceURL,
            isRAW: false,
            cropState: item.cropState,
            to: xpanOutURL,
            options: ExportOptions(format: .jpeg, quality: 0.98, preserveMetadata: true)
        )
        #expect(xpanOutSize.width == 1300)
        #expect(xpanOutSize.height == 480)

        // 3. Crop Top-Left (Red) quadrant -> verify RGB is Red (not Y-flipped Blue!)
        let topLeftCrop = CropState(
            normalizedRect: CGRect(x: 0.05, y: 0.05, width: 0.35, height: 0.35),
            preset: .free
        )
        let redOutURL = tempDir.appendingPathComponent("out_red.png")
        _ = try await ImageExporter.shared.export(
            sourceURL: sourceURL,
            isRAW: false,
            cropState: topLeftCrop,
            to: redOutURL,
            options: ExportOptions(format: .png, quality: 1.0, preserveMetadata: false)
        )
        let redRGB = try sampleCenterPixelRGB(at: redOutURL)
        #expect(redRGB.r > 200 && redRGB.g < 50 && redRGB.b < 50)

        // 4. Rotate 90 deg CW + Flip Horizontal -> Red (orig TL -> TR after 90CW -> TL after HFlip)
        let rotFlipCrop = CropState(
            normalizedRect: CGRect(x: 0.05, y: 0.05, width: 0.35, height: 0.35),
            preset: .free,
            quarterTurns: 1,
            straightenDegrees: 0,
            flipHorizontal: true
        )
        let rotFlipOutURL = tempDir.appendingPathComponent("out_rotflip.png")
        let rotFlipSize = try await ImageExporter.shared.export(
            sourceURL: sourceURL,
            isRAW: false,
            cropState: rotFlipCrop,
            to: rotFlipOutURL,
            options: ExportOptions(format: .png, quality: 1.0, preserveMetadata: false)
        )
        // Oriented size is 800 x 1300 -> 35% width = 280, 35% height = 455
        #expect(abs(rotFlipSize.width - 280) <= 2)
        #expect(abs(rotFlipSize.height - 455) <= 2)
        let rotFlipRGB = try sampleCenterPixelRGB(at: rotFlipOutURL)
        #expect(rotFlipRGB.r > 200 && rotFlipRGB.g < 50 && rotFlipRGB.b < 50)

        // 5. EXIF Orientation 6 (90 CW) portrait image loads with swapped upright dimensions (800 x 1300)
        let portraitURL = tempDir.appendingPathComponent("portrait_exif6.jpg")
        try writeQuadrantJPEG(width: 1300, height: 800, orientation: 6, to: portraitURL)
        let portraitItem = try await ImageLoader.shared.loadPhoto(from: portraitURL, defaultPreset: .xpan)
        #expect(abs(portraitItem.metadata.pixelSize.width - 800) <= 1)
        #expect(abs(portraitItem.metadata.pixelSize.height - 1300) <= 1)

        // 6. 16-bit TIFF export with darkroom black matte border
        var matteCrop = item.cropState
        matteCrop.borderStyle = .blackMatte
        let tiffOutURL = tempDir.appendingPathComponent("out_matte.tiff")
        let tiffSize = try await ImageExporter.shared.export(
            sourceURL: sourceURL,
            isRAW: false,
            cropState: matteCrop,
            to: tiffOutURL,
            options: ExportOptions(format: .tiff, quality: 1.0, preserveMetadata: true)
        )
        #expect(tiffSize.width > 1300)
        #expect(tiffSize.height > 480)
        #expect(FileManager.default.fileExists(atPath: tiffOutURL.path))
    }

    @Test("中英文双语本地化覆盖检查")
    func bilingualLocalizationStrings() {
        let zh = L10n(lang: .zhHans)
        let en = L10n(lang: .en)

        #expect(zh.xpanTitle != en.xpanTitle)
        #expect(zh.exportCurrentPhoto != en.exportCurrentPhoto)
        #expect(zh.dropPromptTitle != en.dropPromptTitle)
        #expect(AspectRatioPreset.free.displayName(in: .zhHans) == "自由比例")
        #expect(AspectRatioPreset.free.displayName(in: .en) == "Freeform")
        #expect(GridOverlayMode.thirds.displayName(in: .en) == "Rule of Thirds")
        #expect(FrameBorderStyle.blackMatte.displayName(in: .en) == "Black Matte")
    }

    // MARK: - Helpers

    private func writeQuadrantJPEG(width: Int, height: Int, orientation: Int, to url: URL) throws {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "Test", code: 1)
        }

        let hw = CGFloat(width) / 2.0
        let hh = CGFloat(height) / 2.0

        // CGContext origin is bottom-left
        ctx.setFillColor(red: 0, green: 0, blue: 1, alpha: 1) // Bottom-Left: Blue
        ctx.fill(CGRect(x: 0, y: 0, width: hw, height: hh))
        ctx.setFillColor(red: 1, green: 1, blue: 0, alpha: 1) // Bottom-Right: Yellow
        ctx.fill(CGRect(x: hw, y: 0, width: hw, height: hh))
        ctx.setFillColor(red: 1, green: 0, blue: 0, alpha: 1) // Top-Left: Red
        ctx.fill(CGRect(x: 0, y: hh, width: hw, height: hh))
        ctx.setFillColor(red: 0, green: 1, blue: 0, alpha: 1) // Top-Right: Green
        ctx.fill(CGRect(x: hw, y: hh, width: hw, height: hh))

        guard let cg = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw NSError(domain: "Test", code: 2)
        }
        let props: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.98,
            kCGImagePropertyOrientation: orientation
        ]
        CGImageDestinationAddImage(dest, cg, props as CFDictionary)
        #expect(CGImageDestinationFinalize(dest))
    }

    private func sampleCenterPixelRGB(at url: URL) throws -> (r: UInt8, g: UInt8, b: UInt8) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw NSError(domain: "Test", code: 3)
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "Test", code: 4)
        }
        ctx.draw(cg, in: CGRect(x: -cg.width / 2, y: -cg.height / 2, width: cg.width, height: cg.height))
        return (pixel[0], pixel[1], pixel[2])
    }
}
