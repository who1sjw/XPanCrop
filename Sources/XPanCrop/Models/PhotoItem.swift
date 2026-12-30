import Foundation
import AppKit
import CoreGraphics

struct PhotoMetadata: Equatable {
    var fileName: String
    var formatLabel: String
    var isRAW: Bool
    var pixelSize: CGSize
    var fileSizeBytes: Int64
    var cameraModel: String?
    var lensModel: String?
    var focalLength: String?
    var aperture: String?
    var shutterSpeed: String?
    var iso: String?
    var colorSpaceName: String?

    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    var exposureSummary: String? {
        let parts = [focalLength, aperture, shutterSpeed, iso].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }
}

struct PhotoItem: Identifiable {
    let id: UUID
    let url: URL
    let metadata: PhotoMetadata
    /// High-resolution preview image (capped around 2800px long edge for crisp, instant editing even for 60MP RAWs)
    /// already normalized to upright EXIF orientation.
    let previewImage: NSImage
    /// Small thumbnail for the filmstrip.
    let thumbnailImage: NSImage
    var cropState: CropState

    init(
        id: UUID = UUID(),
        url: URL,
        metadata: PhotoMetadata,
        previewImage: NSImage,
        thumbnailImage: NSImage,
        defaultPreset: AspectRatioPreset = .xpan
    ) {
        self.id = id
        self.url = url
        self.metadata = metadata
        self.previewImage = previewImage
        self.thumbnailImage = thumbnailImage
        let rect = CropState.defaultRect(for: metadata.pixelSize, preset: defaultPreset)
        self.cropState = CropState(normalizedRect: rect, preset: defaultPreset)
    }
}
