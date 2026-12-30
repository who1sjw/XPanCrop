import SwiftUI

struct InspectorPanel: View {
    @ObservedObject var viewModel: AppViewModel
    let photo: PhotoItem
    @Binding var cropState: CropState

    private let accentColor = Color(red: 0.95, green: 0.68, blue: 0.22)
    private var l10n: L10n { viewModel.l10n }
    private var lang: AppLanguage { viewModel.language }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // 1. Aspect Ratio Section
                sectionHeader(l10n.sectionAspectRatio, badge: cropState.preset.badgeText)
                VStack(spacing: 8) {
                    xpanFeaturedButton

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(AspectRatioPreset.allCases.filter { $0 != .xpan }) { preset in
                            presetChip(preset)
                        }
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                // 2. Crop Range & Position Controls
                sectionHeader(l10n.sectionCropAndComp)
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        actionButton(icon: "arrow.up.left.and.arrow.down.right", title: l10n.maximizeCrop) {
                            viewModel.maximizeCrop()
                        }
                        actionButton(icon: "viewfinder", title: l10n.centerCrop) {
                            viewModel.centerCrop()
                        }
                    }
                    HStack(spacing: 8) {
                        actionButton(icon: "minus.magnifyingglass", title: l10n.shrinkCrop) {
                            viewModel.scaleCrop(by: 0.9)
                        }
                        actionButton(icon: "plus.magnifyingglass", title: l10n.expandCrop) {
                            viewModel.scaleCrop(by: 1.11)
                        }
                    }

                    // Straighten slider
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(l10n.straighten)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                            Spacer()
                            Text(String(format: "%+.1f°", cropState.straightenDegrees))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(abs(cropState.straightenDegrees) > 0.05 ? accentColor : .white.opacity(0.55))
                            if abs(cropState.straightenDegrees) > 0.05 {
                                Button(l10n.resetZero) {
                                    cropState.straightenDegrees = 0
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11))
                                .foregroundStyle(accentColor)
                            }
                        }
                        Slider(value: $cropState.straightenDegrees, in: -15...15, step: 0.1)
                            .tint(accentColor)
                    }
                    .padding(.top, 2)

                    // Rotate 90 & Flip
                    HStack(spacing: 8) {
                        iconButton(icon: "rotate.left", help: l10n.rotateCCWHelp) {
                            viewModel.rotateQuarterTurn(clockwise: false)
                        }
                        iconButton(icon: "rotate.right", help: l10n.rotateCWHelp) {
                            viewModel.rotateQuarterTurn(clockwise: true)
                        }
                        iconButton(
                            icon: "arrow.left.and.right.righttriangle.left.righttriangle.right",
                            help: l10n.flipHorizontalHelp,
                            isActive: cropState.flipHorizontal
                        ) {
                            viewModel.toggleFlipHorizontal()
                        }
                        iconButton(icon: "arrow.counterclockwise", help: l10n.resetAllHelp) {
                            viewModel.resetCurrentPhoto()
                        }
                    }

                    // Grid & Border style
                    HStack {
                        Text(l10n.compositionGrid)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Picker("", selection: $viewModel.gridMode) {
                            ForEach(GridOverlayMode.allCases) { mode in
                                Text(mode.displayName(in: lang)).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 126)
                    }

                    HStack {
                        Text(l10n.frameMatte)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Picker("", selection: $cropState.borderStyle) {
                            ForEach(FrameBorderStyle.allCases) { style in
                                Text(style.displayName(in: lang)).tag(style)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 126)
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                // 3. Export Settings
                sectionHeader(l10n.sectionExportSettings)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(l10n.outputFormat)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Picker("", selection: $viewModel.exportOptions.format) {
                            ForEach(ExportFormat.allCases) { fmt in
                                Text(fmt.displayName(in: lang)).tag(fmt)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 145)
                    }

                    if viewModel.exportOptions.format.supportsQuality {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(l10n.qualityLabel)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.75))
                                Spacer()
                                Text("\(Int((viewModel.exportOptions.quality * 100).rounded()))%")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            Slider(value: $viewModel.exportOptions.quality, in: 0.6...1.0, step: 0.01)
                                .tint(accentColor)
                        }
                    }

                    Toggle(isOn: $viewModel.exportOptions.preserveMetadata) {
                        Text(l10n.preserveMetadata)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .toggleStyle(.checkbox)

                    // Primary Export Buttons
                    Button {
                        viewModel.exportCurrentPhoto()
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text(l10n.exportCurrentPhoto)
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accentColor)
                    .foregroundStyle(.black)
                    .disabled(viewModel.isExporting)

                    if viewModel.photos.count > 1 {
                        Button {
                            viewModel.batchExportAllPhotos()
                        } label: {
                            HStack {
                                Image(systemName: "square.stack.3d.up")
                                Text(l10n.batchExportAll(viewModel.photos.count))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel.isExporting)
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                // 4. Photo Metadata & Output Dimensions
                photoInfoSection
            }
            .padding(16)
        }
        .frame(width: 294)
        .background(Color(red: 0.095, green: 0.098, blue: 0.108))
    }

    // MARK: - Subviews

    private var xpanFeaturedButton: some View {
        let isSelected = cropState.preset == .xpan
        return Button {
            viewModel.setPreset(.xpan)
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .strokeBorder(isSelected ? Color.black : accentColor, lineWidth: 1.5)
                    .frame(width: 30, height: 11)
                VStack(alignment: .leading, spacing: 1) {
                    Text(l10n.xpanTitle)
                        .font(.system(size: 13, weight: .semibold))
                    Text(l10n.xpanSubtitle)
                        .font(.system(size: 10.5))
                        .opacity(isSelected ? 0.78 : 0.6)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? accentColor : Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? accentColor : Color.white.opacity(0.12), lineWidth: 1)
            )
            .foregroundStyle(isSelected ? Color.black : Color.white)
        }
        .buttonStyle(.plain)
    }

    private func presetChip(_ preset: AspectRatioPreset) -> some View {
        let isSelected = cropState.preset == preset
        return Button {
            viewModel.setPreset(preset)
        } label: {
            HStack {
                Text(preset.displayName(in: lang))
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(preset.badgeText)
                    .font(.system(size: 10, design: .monospaced))
                    .opacity(0.65)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? accentColor.opacity(0.22) : Color.white.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isSelected ? accentColor : Color.white.opacity(0.09), lineWidth: 1)
            )
            .foregroundStyle(isSelected ? accentColor : .white.opacity(0.86))
        }
        .buttonStyle(.plain)
    }

    private func actionButton(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .foregroundStyle(.white.opacity(0.88))
        }
        .buttonStyle(.plain)
    }

    private func iconButton(icon: String, help: String, isActive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    (isActive ? accentColor.opacity(0.22) : Color.white.opacity(0.06)),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(isActive ? accentColor : Color.white.opacity(0.08), lineWidth: 1)
                )
                .foregroundStyle(isActive ? accentColor : .white.opacity(0.85))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var photoInfoSection: some View {
        let outPx = cropState.pixelRect(for: photo.metadata.pixelSize)
        let origPx = photo.metadata.pixelSize
        let mp = (outPx.width * outPx.height) / 1_000_000.0

        return VStack(alignment: .leading, spacing: 7) {
            sectionHeader(l10n.sectionPhotoInfo, badge: photo.metadata.formatLabel)

            infoRow(l10n.infoFile, value: photo.metadata.fileName)
            infoRow(l10n.infoOriginal, value: "\(Int(origPx.width)) × \(Int(origPx.height)) px")
            infoRow(l10n.infoCropped, value: "\(Int(outPx.width)) × \(Int(outPx.height)) px (\(String(format: "%.1f", mp)) MP)", highlight: true)
            infoRow(l10n.infoFileSize, value: photo.metadata.formattedFileSize)

            if let cs = photo.metadata.colorSpaceName {
                infoRow(l10n.infoColorSpace, value: cs)
            }
            if let cam = photo.metadata.cameraModel {
                infoRow(l10n.infoCamera, value: cam)
            }
            if let lens = photo.metadata.lensModel {
                infoRow(l10n.infoLens, value: lens)
            }
            if let exp = photo.metadata.exposureSummary {
                infoRow(l10n.infoExposure, value: exp)
            }
        }
    }

    private func infoRow(_ label: String, value: String, highlight: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.45))
                .frame(width: 58, alignment: .leading)
            Text(value)
                .font(.system(size: 11.5, design: highlight ? .monospaced : .default))
                .foregroundStyle(highlight ? accentColor : .white.opacity(0.82))
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }

    private func sectionHeader(_ title: String, badge: String? = nil) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
            if let badge {
                Text(badge)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }
}
