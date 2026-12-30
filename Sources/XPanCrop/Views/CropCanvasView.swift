import SwiftUI
import AppKit

@MainActor
private final class CropDragInteraction: ObservableObject {
    var dragStartRect: CGRect?
    @Published var activeHandle: CropHandle?
    @Published var isDraggingFrame: Bool = false
}

struct CropCanvasView: View {
    let photo: PhotoItem
    @Binding var cropState: CropState
    let gridMode: GridOverlayMode
    let isPreviewingClean: Bool
    let language: AppLanguage

    @StateObject private var interaction = CropDragInteraction()

    private let canvasPadding: CGFloat = 44

    var body: some View {
        GeometryReader { geo in
            let availableSize = CGSize(
                width: max(100, geo.size.width - canvasPadding * 2),
                height: max(100, geo.size.height - canvasPadding * 2)
            )
            let orientedPixelSize = cropState.orientedSize(for: photo.metadata.pixelSize)
            let fittedSize = Self.aspectFit(content: orientedPixelSize, in: availableSize)
            let imageOrigin = CGPoint(
                x: (geo.size.width - fittedSize.width) * 0.5,
                y: (geo.size.height - fittedSize.height) * 0.5
            )
            let imageFrame = CGRect(origin: imageOrigin, size: fittedSize)

            let cropRectInImage = CGRect(
                x: cropState.normalizedRect.origin.x * fittedSize.width,
                y: cropState.normalizedRect.origin.y * fittedSize.height,
                width: cropState.normalizedRect.width * fittedSize.width,
                height: cropState.normalizedRect.height * fittedSize.height
            )
            let cropRectInCanvas = cropRectInImage.offsetBy(dx: imageOrigin.x, dy: imageOrigin.y)

            ZStack(alignment: .topLeading) {
                // Darkroom neutral backdrop
                Color(red: 0.065, green: 0.068, blue: 0.075)
                    .ignoresSafeArea()

                // Rendered photo with exact rotation, flip, and straighten-inscribe transform
                transformedPhotoView(fittedSize: fittedSize, orientedPixelSize: orientedPixelSize)
                    .frame(width: fittedSize.width, height: fittedSize.height)
                    .clipped()
                    .position(x: imageFrame.midX, y: imageFrame.midY)

                if isPreviewingClean {
                    // Clean cropped preview mode: hide everything outside crop frame + optional matte border
                    cleanPreviewMask(canvasSize: geo.size, cropRect: cropRectInCanvas)
                } else {
                    // Dimmed veil outside crop region
                    dimmedOverlay(canvasSize: geo.size, cropRect: cropRectInCanvas)

                    // Crop frame visual chrome: border, grid guides, corner brackets, edge bars
                    cropFrameChrome(cropRect: cropRectInCanvas)

                    // Interactive pan area inside the crop rectangle
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: max(20, cropRectInCanvas.width), height: max(20, cropRectInCanvas.height))
                        .position(x: cropRectInCanvas.midX, y: cropRectInCanvas.midY)
                        .onHover { hovering in
                            if hovering {
                                NSCursor.openHand.push()
                            } else {
                                NSCursor.pop()
                            }
                        }
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("cropCanvas"))
                                .onChanged { value in
                                    if interaction.dragStartRect == nil {
                                        interaction.dragStartRect = cropState.normalizedRect
                                        interaction.isDraggingFrame = true
                                    }
                                    guard let start = interaction.dragStartRect, fittedSize.width > 0, fittedSize.height > 0 else { return }
                                    let dx = value.translation.width / fittedSize.width
                                    let dy = value.translation.height / fittedSize.height
                                    let nx = max(0, min(1.0 - start.width, start.origin.x + dx))
                                    let ny = max(0, min(1.0 - start.height, start.origin.y + dy))
                                    cropState.normalizedRect = CGRect(x: nx, y: ny, width: start.width, height: start.height)
                                }
                                .onEnded { _ in
                                    interaction.dragStartRect = nil
                                    interaction.isDraggingFrame = false
                                }
                        )

                    // 8 resize handles (4 corners + 4 edges)
                    ForEach(CropHandle.allCases, id: \.self) { handle in
                        resizeHandleOverlay(
                            handle: handle,
                            cropRect: cropRectInCanvas,
                            fittedSize: fittedSize,
                            orientedPixelSize: orientedPixelSize
                        )
                    }

                    // Live floating readout badge above or below the crop frame
                    liveDimensionPill(cropRect: cropRectInCanvas, canvasSize: geo.size)
                }
            }
            .coordinateSpace(name: "cropCanvas")
        }
    }

    // MARK: - Transformed Photo Layer

    @ViewBuilder
    private func transformedPhotoView(fittedSize: CGSize, orientedPixelSize: CGSize) -> some View {
        let isOddTurn = (cropState.quarterTurns % 2) == 1
        let unrotatedW = isOddTurn ? fittedSize.height : fittedSize.width
        let unrotatedH = isOddTurn ? fittedSize.width : fittedSize.height
        let inscribeScale = CropMath.straightenInscribeScale(
            degrees: cropState.straightenDegrees,
            imageSize: orientedPixelSize
        )

        Image(nsImage: photo.previewImage)
            .resizable()
            .interpolation(.high)
            .frame(width: unrotatedW, height: unrotatedH)
            .rotationEffect(.degrees(Double(cropState.quarterTurns) * 90.0))
            .scaleEffect(x: cropState.flipHorizontal ? -1 : 1, y: 1)
            .rotationEffect(.degrees(cropState.straightenDegrees))
            .scaleEffect(inscribeScale)
    }

    // MARK: - Overlays

    private func dimmedOverlay(canvasSize: CGSize, cropRect: CGRect) -> some View {
        Canvas { ctx, size in
            var path = Path(CGRect(origin: .zero, size: size))
            path.addRect(cropRect)
            ctx.fill(
                path,
                with: .color(Color.black.opacity(interaction.isDraggingFrame || interaction.activeHandle != nil ? 0.76 : 0.66)),
                style: FillStyle(eoFill: true)
            )
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        .allowsHitTesting(false)
    }

    private func cleanPreviewMask(canvasSize: CGSize, cropRect: CGRect) -> some View {
        ZStack {
            Canvas { ctx, size in
                var path = Path(CGRect(origin: .zero, size: size))
                path.addRect(cropRect)
                ctx.fill(
                    path,
                    with: .color(Color(red: 0.045, green: 0.047, blue: 0.052)),
                    style: FillStyle(eoFill: true)
                )
            }
            .frame(width: canvasSize.width, height: canvasSize.height)

            if cropState.borderStyle != .none {
                let pad = max(8, min(cropRect.width, cropRect.height) * 0.06)
                let matteColor: Color = cropState.borderStyle == .blackMatte
                    ? Color(red: 0.05, green: 0.05, blue: 0.055)
                    : Color(red: 0.97, green: 0.97, blue: 0.96)
                Path { path in
                    path.addRect(cropRect.insetBy(dx: -pad, dy: -pad))
                    path.addRect(cropRect)
                }
                .fill(matteColor, style: FillStyle(eoFill: true))
                .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 8)
            }
        }
        .allowsHitTesting(false)
    }

    private func cropFrameChrome(cropRect: CGRect) -> some View {
        let isActive = interaction.isDraggingFrame || interaction.activeHandle != nil
        let accent = Color(red: 0.95, green: 0.68, blue: 0.22) // Hasselblad warm amber

        return Canvas { ctx, _ in
            // 1. Optional composition grid
            if gridMode != .none {
                let gridColor = Color.white.opacity(isActive ? 0.42 : 0.24)
                var gridPath = Path()

                switch gridMode {
                case .thirds:
                    for i in 1...2 {
                        let f = CGFloat(i) / 3.0
                        let vx = cropRect.minX + cropRect.width * f
                        gridPath.move(to: CGPoint(x: vx, y: cropRect.minY))
                        gridPath.addLine(to: CGPoint(x: vx, y: cropRect.maxY))
                        let hy = cropRect.minY + cropRect.height * f
                        gridPath.move(to: CGPoint(x: cropRect.minX, y: hy))
                        gridPath.addLine(to: CGPoint(x: cropRect.maxX, y: hy))
                    }
                case .golden:
                    let ratios: [CGFloat] = [0.381966, 0.618034]
                    for f in ratios {
                        let vx = cropRect.minX + cropRect.width * f
                        gridPath.move(to: CGPoint(x: vx, y: cropRect.minY))
                        gridPath.addLine(to: CGPoint(x: vx, y: cropRect.maxY))
                        let hy = cropRect.minY + cropRect.height * f
                        gridPath.move(to: CGPoint(x: cropRect.minX, y: hy))
                        gridPath.addLine(to: CGPoint(x: cropRect.maxX, y: hy))
                    }
                case .center:
                    gridPath.move(to: CGPoint(x: cropRect.midX, y: cropRect.minY))
                    gridPath.addLine(to: CGPoint(x: cropRect.midX, y: cropRect.maxY))
                    gridPath.move(to: CGPoint(x: cropRect.minX, y: cropRect.midY))
                    gridPath.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.midY))
                case .none:
                    break
                }

                ctx.stroke(gridPath, with: .color(gridColor), lineWidth: 0.75)
            }

            // 2. Outer crisp frame border
            let borderColor = isActive ? accent.opacity(0.95) : Color.white.opacity(0.88)
            ctx.stroke(Path(cropRect), with: .color(borderColor), lineWidth: 1.0)

            // 3. Corner L-brackets (classic rangefinder viewfinder corners)
            let bracketLen = min(20.0, min(cropRect.width, cropRect.height) * 0.28)
            var brackets = Path()
            // Top-left
            brackets.move(to: CGPoint(x: cropRect.minX, y: cropRect.minY + bracketLen))
            brackets.addLine(to: CGPoint(x: cropRect.minX, y: cropRect.minY))
            brackets.addLine(to: CGPoint(x: cropRect.minX + bracketLen, y: cropRect.minY))
            // Top-right
            brackets.move(to: CGPoint(x: cropRect.maxX - bracketLen, y: cropRect.minY))
            brackets.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.minY))
            brackets.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.minY + bracketLen))
            // Bottom-left
            brackets.move(to: CGPoint(x: cropRect.minX, y: cropRect.maxY - bracketLen))
            brackets.addLine(to: CGPoint(x: cropRect.minX, y: cropRect.maxY))
            brackets.addLine(to: CGPoint(x: cropRect.minX + bracketLen, y: cropRect.maxY))
            // Bottom-right
            brackets.move(to: CGPoint(x: cropRect.maxX - bracketLen, y: cropRect.maxY))
            brackets.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.maxY))
            brackets.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.maxY - bracketLen))

            ctx.stroke(
                brackets,
                with: .color(isActive ? accent : Color.white),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .square, lineJoin: .miter)
            )

            // 4. Mid-edge grip ticks
            let tickLen = min(18.0, min(cropRect.width, cropRect.height) * 0.22)
            var ticks = Path()
            ticks.move(to: CGPoint(x: cropRect.midX - tickLen * 0.5, y: cropRect.minY))
            ticks.addLine(to: CGPoint(x: cropRect.midX + tickLen * 0.5, y: cropRect.minY))
            ticks.move(to: CGPoint(x: cropRect.midX - tickLen * 0.5, y: cropRect.maxY))
            ticks.addLine(to: CGPoint(x: cropRect.midX + tickLen * 0.5, y: cropRect.maxY))
            ticks.move(to: CGPoint(x: cropRect.minX, y: cropRect.midY - tickLen * 0.5))
            ticks.addLine(to: CGPoint(x: cropRect.minX, y: cropRect.midY + tickLen * 0.5))
            ticks.move(to: CGPoint(x: cropRect.maxX, y: cropRect.midY - tickLen * 0.5))
            ticks.addLine(to: CGPoint(x: cropRect.maxX, y: cropRect.midY + tickLen * 0.5))

            ctx.stroke(
                ticks,
                with: .color(Color.white.opacity(0.9)),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
            )
        }
        .allowsHitTesting(false)
    }

    private func resizeHandleOverlay(
        handle: CropHandle,
        cropRect: CGRect,
        fittedSize: CGSize,
        orientedPixelSize: CGSize
    ) -> some View {
        let pos = handlePosition(for: handle, in: cropRect)
        let hitSize = handleHitSize(for: handle, in: cropRect)

        return Color.clear
            .contentShape(Rectangle())
            .frame(width: hitSize.width, height: hitSize.height)
            .position(pos)
            .onHover { hovering in
                if hovering {
                    cursor(for: handle).push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("cropCanvas"))
                    .onChanged { value in
                        if interaction.dragStartRect == nil {
                            interaction.dragStartRect = cropState.normalizedRect
                            interaction.activeHandle = handle
                        }
                        guard let start = interaction.dragStartRect, fittedSize.width > 0, fittedSize.height > 0 else { return }
                        let deltaNorm = CGSize(
                            width: value.translation.width / fittedSize.width,
                            height: value.translation.height / fittedSize.height
                        )
                        cropState.normalizedRect = CropMath.resizedRect(
                            from: start,
                            handle: handle,
                            deltaNormalized: deltaNorm,
                            imageSize: orientedPixelSize,
                            lockedRatio: cropState.preset.ratio
                        )
                    }
                    .onEnded { _ in
                        interaction.dragStartRect = nil
                        interaction.activeHandle = nil
                    }
            )
    }

    private func liveDimensionPill(cropRect: CGRect, canvasSize: CGSize) -> some View {
        let px = cropState.pixelRect(for: photo.metadata.pixelSize)
        let showAbove = cropRect.minY > 36
        let pillY = showAbove ? max(18, cropRect.minY - 18) : min(canvasSize.height - 18, cropRect.maxY + 18)
        let pillX = max(110, min(canvasSize.width - 110, cropRect.midX))

        return HStack(spacing: 6) {
            Text(cropState.preset.displayName(in: language))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(red: 0.95, green: 0.68, blue: 0.22))
            Text(cropState.preset.badgeText)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
            Text("·")
                .foregroundStyle(.white.opacity(0.35))
            Text("\(Int(px.width)) × \(Int(px.height)) px")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.92))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(.black.opacity(0.72), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
        .position(x: pillX, y: pillY)
        .allowsHitTesting(false)
    }

    // MARK: - Geometry Helpers

    private static func aspectFit(content: CGSize, in container: CGSize) -> CGSize {
        guard content.width > 0, content.height > 0, container.width > 0, container.height > 0 else {
            return container
        }
        let scale = min(container.width / content.width, container.height / content.height)
        return CGSize(width: content.width * scale, height: content.height * scale)
    }

    private func handlePosition(for handle: CropHandle, in r: CGRect) -> CGPoint {
        switch handle {
        case .topLeft: return CGPoint(x: r.minX, y: r.minY)
        case .topRight: return CGPoint(x: r.maxX, y: r.minY)
        case .bottomLeft: return CGPoint(x: r.minX, y: r.maxY)
        case .bottomRight: return CGPoint(x: r.maxX, y: r.maxY)
        case .top: return CGPoint(x: r.midX, y: r.minY)
        case .bottom: return CGPoint(x: r.midX, y: r.maxY)
        case .left: return CGPoint(x: r.minX, y: r.midY)
        case .right: return CGPoint(x: r.maxX, y: r.midY)
        }
    }

    private func handleHitSize(for handle: CropHandle, in r: CGRect) -> CGSize {
        switch handle {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return CGSize(width: 28, height: 28)
        case .top, .bottom:
            return CGSize(width: max(24, r.width - 34), height: 20)
        case .left, .right:
            return CGSize(width: 20, height: max(24, r.height - 34))
        }
    }

    private func cursor(for handle: CropHandle) -> NSCursor {
        switch handle {
        case .left, .right: return .resizeLeftRight
        case .top, .bottom: return .resizeUpDown
        case .topLeft, .bottomRight, .topRight, .bottomLeft: return .crosshair
        }
    }
}
