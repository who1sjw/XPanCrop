import Foundation
import CoreGraphics

/// Represents a normalized crop rectangle in image coordinates (origin top-left, x/y/width/height in 0...1)
/// plus geometric transforms (90-degree rotation steps, fine straighten angle, horizontal flip).
struct CropState: Equatable {
    /// Normalized rectangle in the post-rotation/straightened image coordinate space (top-left origin, 0...1).
    var normalizedRect: CGRect
    var preset: AspectRatioPreset = .xpan
    /// 90-degree clockwise rotation steps: 0, 1, 2, 3.
    var quarterTurns: Int = 0
    /// Fine horizon straightening angle in degrees (-15...15).
    var straightenDegrees: Double = 0
    var flipHorizontal: Bool = false
    var borderStyle: FrameBorderStyle = .none

    static let minimumNormalizedSpan: CGFloat = 0.04

    init(
        normalizedRect: CGRect = CGRect(x: 0, y: 0.2, width: 1, height: 0.6),
        preset: AspectRatioPreset = .xpan,
        quarterTurns: Int = 0,
        straightenDegrees: Double = 0,
        flipHorizontal: Bool = false,
        borderStyle: FrameBorderStyle = .none
    ) {
        self.normalizedRect = normalizedRect
        self.preset = preset
        self.quarterTurns = ((quarterTurns % 4) + 4) % 4
        self.straightenDegrees = straightenDegrees
        self.flipHorizontal = flipHorizontal
        self.borderStyle = borderStyle
    }

    /// Computes the largest centered crop rectangle for a given pixel image size and aspect preset.
    static func defaultRect(for imageSize: CGSize, preset: AspectRatioPreset) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        guard let targetRatio = preset.ratio else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }

        let imageRatio = imageSize.width / imageSize.height
        let normW: CGFloat
        let normH: CGFloat

        if imageRatio >= targetRatio {
            // Image is wider than target ratio -> full height, narrower width
            normH = 1.0
            normW = targetRatio / imageRatio
        } else {
            // Image is taller than target ratio (typical 3:2 / 4:3 cropped to XPan 65:24) -> full width
            normW = 1.0
            normH = imageRatio / targetRatio
        }

        let x = (1.0 - normW) * 0.5
        let y = (1.0 - normH) * 0.5
        return CGRect(x: x, y: y, width: normW, height: normH)
    }

    /// Effective pixel dimensions of the rotated image (before cropping).
    func orientedSize(for originalSize: CGSize) -> CGSize {
        if quarterTurns % 2 == 1 {
            return CGSize(width: originalSize.height, height: originalSize.width)
        }
        return originalSize
    }

    /// Exact pixel crop rectangle in top-left origin space of the oriented image.
    func pixelRect(for originalSize: CGSize) -> CGRect {
        let size = orientedSize(for: originalSize)
        guard size.width > 0, size.height > 0 else { return .zero }

        let x = max(0, min(size.width - 1, (normalizedRect.origin.x * size.width).rounded()))
        let y = max(0, min(size.height - 1, (normalizedRect.origin.y * size.height).rounded()))
        let maxW = size.width - x
        let maxH = size.height - y
        var w = max(1, min(maxW, (normalizedRect.width * size.width).rounded()))
        var h = max(1, min(maxH, (normalizedRect.height * size.height).rounded()))

        // Keep exact aspect ratio within 1 pixel if locked
        if let ratio = preset.ratio {
            let expectedH = (w / ratio).rounded()
            if expectedH >= 1 && expectedH <= maxH {
                h = expectedH
            } else {
                let expectedW = (h * ratio).rounded()
                if expectedW >= 1 && expectedW <= maxW {
                    w = expectedW
                }
            }
        }
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// Re-centers a crop rect for a new preset while preserving its previous center point as much as possible.
    mutating func applyPreset(_ newPreset: AspectRatioPreset, originalSize: CGSize) {
        self.preset = newPreset
        let size = orientedSize(for: originalSize)
        guard size.width > 0, size.height > 0 else { return }

        guard let targetRatio = newPreset.ratio else {
            // Free mode keeps current rect
            return
        }

        let currentCenter = CGPoint(x: normalizedRect.midX, y: normalizedRect.midY)
        let imageRatio = size.width / size.height

        // Try to maximize coverage while staying close to the user's chosen center
        let maxRect = CropState.defaultRect(for: size, preset: newPreset)
        let w = maxRect.width
        let h = maxRect.height
        let clampedX = max(0, min(1.0 - w, currentCenter.x - w * 0.5))
        let clampedY = max(0, min(1.0 - h, currentCenter.y - h * 0.5))

        // Verify exact ratio in normalized coords: (w * imgW) / (h * imgH) == targetRatio
        let adjustedH = (w * imageRatio) / targetRatio
        let finalH = min(1.0, adjustedH)
        let finalW = (finalH * targetRatio) / imageRatio
        let fx = max(0, min(1.0 - finalW, clampedX))
        let fy = max(0, min(1.0 - finalH, clampedY))

        self.normalizedRect = CGRect(x: fx, y: fy, width: finalW, height: finalH)
    }

    /// Moves the crop rectangle by normalized delta (dx, dy), clamped within [0, 1].
    mutating func translate(dx: CGFloat, dy: CGFloat) {
        let newX = max(0, min(1.0 - normalizedRect.width, normalizedRect.origin.x + dx))
        let newY = max(0, min(1.0 - normalizedRect.height, normalizedRect.origin.y + dy))
        normalizedRect.origin = CGPoint(x: newX, y: newY)
    }

    /// Scales the crop rectangle uniformly around its center by factor (>1 enlarges, <1 shrinks), clamped to [0, 1].
    mutating func scaleAroundCenter(factor: CGFloat, originalSize: CGSize) {
        let size = orientedSize(for: originalSize)
        guard size.width > 0, size.height > 0 else { return }
        let maxRect = CropState.defaultRect(for: size, preset: preset)
        let minScale: CGFloat = 0.1
        let targetW = max(maxRect.width * minScale, min(maxRect.width, normalizedRect.width * factor))
        let targetH: CGFloat
        if let ratio = preset.ratio {
            let imageRatio = size.width / size.height
            targetH = (targetW * imageRatio) / ratio
        } else {
            targetH = max(CropState.minimumNormalizedSpan, min(1.0, normalizedRect.height * factor))
        }
        let cx = normalizedRect.midX
        let cy = normalizedRect.midY
        let nx = max(0, min(1.0 - targetW, cx - targetW * 0.5))
        let ny = max(0, min(1.0 - targetH, cy - targetH * 0.5))
        normalizedRect = CGRect(x: nx, y: ny, width: targetW, height: targetH)
    }
}

enum CropHandle: CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
    case top, bottom, left, right
}

enum CropMath {
    /// Computes an updated normalized crop rect when dragging a corner or edge handle.
    /// Operates cleanly in pixel space of the oriented image and converts back to normalized [0, 1],
    /// guaranteeing exact aspect ratio locking and strict image bounds clamping.
    static func resizedRect(
        from startNormalizedRect: CGRect,
        handle: CropHandle,
        deltaNormalized: CGSize,
        imageSize: CGSize,
        lockedRatio: CGFloat?
    ) -> CGRect {
        guard imageSize.width > 1, imageSize.height > 1 else { return startNormalizedRect }

        let imgW = imageSize.width
        let imgH = imageSize.height

        let startPx = CGRect(
            x: startNormalizedRect.origin.x * imgW,
            y: startNormalizedRect.origin.y * imgH,
            width: startNormalizedRect.width * imgW,
            height: startNormalizedRect.height * imgH
        )
        let dx = deltaNormalized.width * imgW
        let dy = deltaNormalized.height * imgH

        let minDimPx = max(24.0, min(imgW, imgH) * CropState.minimumNormalizedSpan)

        guard let ratio = lockedRatio else {
            // Free aspect ratio resize
            var minX = startPx.minX
            var maxX = startPx.maxX
            var minY = startPx.minY
            var maxY = startPx.maxY

            switch handle {
            case .topLeft:
                minX = max(0, min(maxX - minDimPx, minX + dx))
                minY = max(0, min(maxY - minDimPx, minY + dy))
            case .topRight:
                maxX = min(imgW, max(minX + minDimPx, maxX + dx))
                minY = max(0, min(maxY - minDimPx, minY + dy))
            case .bottomLeft:
                minX = max(0, min(maxX - minDimPx, minX + dx))
                maxY = min(imgH, max(minY + minDimPx, maxY + dy))
            case .bottomRight:
                maxX = min(imgW, max(minX + minDimPx, maxX + dx))
                maxY = min(imgH, max(minY + minDimPx, maxY + dy))
            case .top:
                minY = max(0, min(maxY - minDimPx, minY + dy))
            case .bottom:
                maxY = min(imgH, max(minY + minDimPx, maxY + dy))
            case .left:
                minX = max(0, min(maxX - minDimPx, minX + dx))
            case .right:
                maxX = min(imgW, max(minX + minDimPx, maxX + dx))
            }

            return CGRect(
                x: minX / imgW,
                y: minY / imgH,
                width: (maxX - minX) / imgW,
                height: (maxY - minY) / imgH
            )
        }

        // Aspect-ratio locked resize
        let minW = ratio >= 1 ? minDimPx * ratio : minDimPx
        let minH = ratio >= 1 ? minDimPx : minDimPx / ratio

        let resultPx: CGRect
        switch handle {
        case .topLeft:
            let anchorX = startPx.maxX
            let anchorY = startPx.maxY
            let maxW = min(anchorX, anchorY * ratio)
            let proposedW = anchorX - (startPx.minX + dx)
            let proposedWFromY = (anchorY - (startPx.minY + dy)) * ratio
            let chosenW = abs(dx) >= abs(dy) * ratio ? proposedW : proposedWFromY
            let w = max(min(minW, maxW), min(maxW, chosenW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX - w, y: anchorY - h, width: w, height: h)

        case .topRight:
            let anchorX = startPx.minX
            let anchorY = startPx.maxY
            let maxW = min(imgW - anchorX, anchorY * ratio)
            let proposedW = (startPx.maxX + dx) - anchorX
            let proposedWFromY = (anchorY - (startPx.minY + dy)) * ratio
            let chosenW = abs(dx) >= abs(dy) * ratio ? proposedW : proposedWFromY
            let w = max(min(minW, maxW), min(maxW, chosenW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX, y: anchorY - h, width: w, height: h)

        case .bottomLeft:
            let anchorX = startPx.maxX
            let anchorY = startPx.minY
            let maxW = min(anchorX, (imgH - anchorY) * ratio)
            let proposedW = anchorX - (startPx.minX + dx)
            let proposedWFromY = ((startPx.maxY + dy) - anchorY) * ratio
            let chosenW = abs(dx) >= abs(dy) * ratio ? proposedW : proposedWFromY
            let w = max(min(minW, maxW), min(maxW, chosenW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX - w, y: anchorY, width: w, height: h)

        case .bottomRight:
            let anchorX = startPx.minX
            let anchorY = startPx.minY
            let maxW = min(imgW - anchorX, (imgH - anchorY) * ratio)
            let proposedW = (startPx.maxX + dx) - anchorX
            let proposedWFromY = ((startPx.maxY + dy) - anchorY) * ratio
            let chosenW = abs(dx) >= abs(dy) * ratio ? proposedW : proposedWFromY
            let w = max(min(minW, maxW), min(maxW, chosenW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX, y: anchorY, width: w, height: h)

        case .left:
            let anchorX = startPx.maxX
            let centerY = startPx.midY
            let maxHFromBounds = min(centerY, imgH - centerY) * 2
            let maxW = min(anchorX, maxHFromBounds * ratio)
            let proposedW = anchorX - (startPx.minX + dx)
            let w = max(min(minW, maxW), min(maxW, proposedW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX - w, y: centerY - h * 0.5, width: w, height: h)

        case .right:
            let anchorX = startPx.minX
            let centerY = startPx.midY
            let maxHFromBounds = min(centerY, imgH - centerY) * 2
            let maxW = min(imgW - anchorX, maxHFromBounds * ratio)
            let proposedW = (startPx.maxX + dx) - anchorX
            let w = max(min(minW, maxW), min(maxW, proposedW))
            let h = w / ratio
            resultPx = CGRect(x: anchorX, y: centerY - h * 0.5, width: w, height: h)

        case .top:
            let anchorY = startPx.maxY
            let centerX = startPx.midX
            let maxWFromBounds = min(centerX, imgW - centerX) * 2
            let maxH = min(anchorY, maxWFromBounds / ratio)
            let proposedH = anchorY - (startPx.minY + dy)
            let h = max(min(minH, maxH), min(maxH, proposedH))
            let w = h * ratio
            resultPx = CGRect(x: centerX - w * 0.5, y: anchorY - h, width: w, height: h)

        case .bottom:
            let anchorY = startPx.minY
            let centerX = startPx.midX
            let maxWFromBounds = min(centerX, imgW - centerX) * 2
            let maxH = min(imgH - anchorY, maxWFromBounds / ratio)
            let proposedH = (startPx.maxY + dy) - anchorY
            let h = max(min(minH, maxH), min(maxH, proposedH))
            let w = h * ratio
            resultPx = CGRect(x: centerX - w * 0.5, y: anchorY, width: w, height: h)
        }

        // Clamp defensively against floating-point drift
        let clampedX = max(0, min(imgW - resultPx.width, resultPx.origin.x))
        let clampedY = max(0, min(imgH - resultPx.height, resultPx.origin.y))
        return CGRect(
            x: clampedX / imgW,
            y: clampedY / imgH,
            width: resultPx.width / imgW,
            height: resultPx.height / imgH
        )
    }

    /// Computes the inscribed scale factor needed when straightening an image by `degrees`
    /// so that no empty black corner triangles appear inside the cropped/rotated frame.
    static func straightenInscribeScale(degrees: Double, imageSize: CGSize) -> CGFloat {
        guard abs(degrees) > 0.001, imageSize.width > 0, imageSize.height > 0 else { return 1.0 }
        let rad = abs(degrees) * .pi / 180.0
        let cosA = cos(rad)
        let sinA = sin(rad)
        let w = Double(imageSize.width)
        let h = Double(imageSize.height)
        // Minimum uniform zoom factor so the rotated rectangle fully covers the original W x H frame
        let scaleW = (w * cosA + h * sinA) / w
        let scaleH = (w * sinA + h * cosA) / h
        return CGFloat(max(scaleW, scaleH))
    }
}
