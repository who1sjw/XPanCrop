import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ToastMessage: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let isError: Bool
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var language: AppLanguage = AppLanguage.initial {
        didSet { language.persist() }
    }
    @Published var photos: [PhotoItem] = []
    @Published var selectedPhotoID: UUID?
    @Published var gridMode: GridOverlayMode = .thirds
    @Published var exportOptions: ExportOptions = ExportOptions()
    @Published var isPreviewingClean: Bool = false
    @Published var isLoading: Bool = false
    @Published var loadingStatus: String = ""
    @Published var isExporting: Bool = false
    @Published var exportProgress: Double = 0
    @Published var isDropTargeted: Bool = false
    @Published var toast: ToastMessage?

    var l10n: L10n { L10n(lang: language) }

    private var toastDismissTask: Task<Void, Never>?

    var selectedIndex: Int? {
        guard let id = selectedPhotoID else { return nil }
        return photos.firstIndex(where: { $0.id == id })
    }

    var currentPhoto: PhotoItem? {
        guard let idx = selectedIndex else { return nil }
        return photos[idx]
    }

    func bindingForCurrentCropState() -> Binding<CropState>? {
        guard let idx = selectedIndex else { return nil }
        return Binding(
            get: { [weak self] in
                guard let self, self.photos.indices.contains(idx) else { return CropState() }
                return self.photos[idx].cropState
            },
            set: { [weak self] newValue in
                guard let self, self.photos.indices.contains(idx) else { return }
                self.photos[idx].cropState = newValue
            }
        )
    }

    func showToast(_ text: String, isError: Bool = false) {
        toastDismissTask?.cancel()
        toast = ToastMessage(text: text, isError: isError)
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 3_600_000_000)
            if !Task.isCancelled {
                self.toast = nil
            }
        }
    }

    // MARK: - Open / Import Photos

    func openPhotosPanel() {
        let panel = NSOpenPanel()
        panel.title = l10n.openPanelTitle
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = SupportedImageFormats.allowedContentTypes

        if panel.runModal() == .OK {
            loadURLs(panel.urls)
        }
    }

    func loadURLs(_ urls: [URL]) {
        let expanded = Self.expandImageURLs(from: urls)
        guard !expanded.isEmpty else {
            showToast(l10n.noSupportedFilesToast, isError: true)
            return
        }

        isLoading = true
        loadingStatus = l10n.loadingProgress(0, expanded.count)

        Task {
            var loadedCount = 0
            var failedNames: [String] = []

            for (index, url) in expanded.enumerated() {
                // Skip duplicates already loaded
                if let existing = photos.first(where: { $0.url == url }) {
                    selectedPhotoID = existing.id
                    loadedCount += 1
                    continue
                }

                loadingStatus = l10n.loadingProgress(index + 1, expanded.count, fileName: url.lastPathComponent)
                do {
                    let item = try await ImageLoader.shared.loadPhoto(from: url, defaultPreset: .xpan)
                    photos.append(item)
                    if loadedCount == 0 {
                        selectedPhotoID = item.id
                    }
                    loadedCount += 1
                } catch {
                    failedNames.append(url.lastPathComponent)
                }
            }

            isLoading = false
            loadingStatus = ""

            if !failedNames.isEmpty {
                let sample = failedNames.prefix(2).joined(separator: ", ")
                showToast(l10n.partialLoadFailedToast(sample), isError: true)
            } else if expanded.count > 1 {
                showToast(l10n.loadedMultipleToast(loadedCount))
            }
        }
    }

    private static func expandImageURLs(from urls: [URL]) -> [URL] {
        var result: [URL] = []
        let fm = FileManager.default
        for url in urls {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                if let contents = try? fm.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                ) {
                    let sorted = contents.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
                    for child in sorted where SupportedImageFormats.isSupported(url: child) {
                        result.append(child)
                    }
                }
            } else if SupportedImageFormats.isSupported(url: url) {
                result.append(url)
            }
        }
        return result
    }

    func removePhoto(_ id: UUID) {
        guard let idx = photos.firstIndex(where: { $0.id == id }) else { return }
        photos.remove(at: idx)
        if selectedPhotoID == id {
            if photos.isEmpty {
                selectedPhotoID = nil
            } else {
                let nextIdx = min(idx, photos.count - 1)
                selectedPhotoID = photos[nextIdx].id
            }
        }
    }

    func selectNextPhoto() {
        guard let idx = selectedIndex, photos.count > 1 else { return }
        let next = (idx + 1) % photos.count
        selectedPhotoID = photos[next].id
    }

    func selectPreviousPhoto() {
        guard let idx = selectedIndex, photos.count > 1 else { return }
        let prev = (idx - 1 + photos.count) % photos.count
        selectedPhotoID = photos[prev].id
    }

    // MARK: - Crop Manipulation

    func setPreset(_ preset: AspectRatioPreset) {
        guard let idx = selectedIndex else { return }
        let size = photos[idx].metadata.pixelSize
        photos[idx].cropState.applyPreset(preset, originalSize: size)
    }

    func rotateQuarterTurn(clockwise: Bool) {
        guard let idx = selectedIndex else { return }
        let delta = clockwise ? 1 : 3
        photos[idx].cropState.quarterTurns = (photos[idx].cropState.quarterTurns + delta) % 4
        let oriented = photos[idx].cropState.orientedSize(for: photos[idx].metadata.pixelSize)
        photos[idx].cropState.normalizedRect = CropState.defaultRect(for: oriented, preset: photos[idx].cropState.preset)
    }

    func toggleFlipHorizontal() {
        guard let idx = selectedIndex else { return }
        photos[idx].cropState.flipHorizontal.toggle()
        // Mirror the normalized crop X so the visual region follows naturally
        let rect = photos[idx].cropState.normalizedRect
        photos[idx].cropState.normalizedRect.origin.x = max(0, min(1.0 - rect.width, 1.0 - rect.maxX))
    }

    func centerCrop() {
        guard let idx = selectedIndex else { return }
        let rect = photos[idx].cropState.normalizedRect
        photos[idx].cropState.normalizedRect.origin = CGPoint(
            x: (1.0 - rect.width) * 0.5,
            y: (1.0 - rect.height) * 0.5
        )
    }

    func maximizeCrop() {
        guard let idx = selectedIndex else { return }
        let oriented = photos[idx].cropState.orientedSize(for: photos[idx].metadata.pixelSize)
        photos[idx].cropState.normalizedRect = CropState.defaultRect(for: oriented, preset: photos[idx].cropState.preset)
    }

    func resetCurrentPhoto() {
        guard let idx = selectedIndex else { return }
        let size = photos[idx].metadata.pixelSize
        let preset = photos[idx].cropState.preset
        photos[idx].cropState = CropState(
            normalizedRect: CropState.defaultRect(for: size, preset: preset),
            preset: preset
        )
    }

    func scaleCrop(by factor: CGFloat) {
        guard let idx = selectedIndex else { return }
        let size = photos[idx].metadata.pixelSize
        photos[idx].cropState.scaleAroundCenter(factor: factor, originalSize: size)
    }

    func nudgeCrop(dx: CGFloat, dy: CGFloat) {
        guard let idx = selectedIndex else { return }
        photos[idx].cropState.translate(dx: dx, dy: dy)
    }

    func cycleGridMode() {
        let all = GridOverlayMode.allCases
        if let idx = all.firstIndex(of: gridMode) {
            gridMode = all[(idx + 1) % all.count]
        }
    }

    // MARK: - Export

    func exportCurrentPhoto() {
        guard let photo = currentPhoto else { return }
        let panel = NSSavePanel()
        panel.title = l10n.savePanelTitle
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = ImageExporter.suggestedFilename(
            for: photo.url,
            preset: photo.cropState.preset,
            format: exportOptions.format
        )
        switch exportOptions.format {
        case .jpeg: panel.allowedContentTypes = [.jpeg]
        case .png: panel.allowedContentTypes = [.png]
        case .tiff: panel.allowedContentTypes = [.tiff]
        case .heic: panel.allowedContentTypes = [.heic]
        }

        if panel.runModal() == .OK, let destURL = panel.url {
            isExporting = true
            exportProgress = 0.25
            let opts = exportOptions
            let cropState = photo.cropState
            let sourceURL = photo.url
            let isRAW = photo.metadata.isRAW

            Task {
                do {
                    let outSize = try await ImageExporter.shared.export(
                        sourceURL: sourceURL,
                        isRAW: isRAW,
                        cropState: cropState,
                        to: destURL,
                        options: opts
                    )
                    isExporting = false
                    exportProgress = 1.0
                    showToast(l10n.exportSuccessToast(fileName: destURL.lastPathComponent, width: Int(outSize.width), height: Int(outSize.height)))
                } catch {
                    isExporting = false
                    showToast(l10n.exportFailedToast(error.localizedDescription), isError: true)
                }
            }
        }
    }

    func batchExportAllPhotos() {
        guard !photos.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.title = l10n.batchFolderTitle
        panel.prompt = l10n.batchFolderPrompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let folderURL = panel.url {
            let items = photos
            let opts = exportOptions
            isExporting = true
            exportProgress = 0

            Task {
                var succeeded = 0
                var failed = 0
                for (index, item) in items.enumerated() {
                    let fileName = ImageExporter.suggestedFilename(
                        for: item.url,
                        preset: item.cropState.preset,
                        format: opts.format
                    )
                    let destURL = Self.uniqueDestinationURL(in: folderURL, fileName: fileName)
                    do {
                        _ = try await ImageExporter.shared.export(
                            sourceURL: item.url,
                            isRAW: item.metadata.isRAW,
                            cropState: item.cropState,
                            to: destURL,
                            options: opts
                        )
                        succeeded += 1
                    } catch {
                        failed += 1
                    }
                    exportProgress = Double(index + 1) / Double(items.count)
                }
                isExporting = false
                if failed == 0 {
                    showToast(l10n.batchExportSuccessToast(count: succeeded, folderName: folderURL.lastPathComponent))
                } else {
                    showToast(l10n.batchExportPartialToast(succeeded: succeeded, failed: failed), isError: true)
                }
            }
        }
    }

    private static func uniqueDestinationURL(in folder: URL, fileName: String) -> URL {
        let fm = FileManager.default
        var candidate = folder.appendingPathComponent(fileName)
        if !fm.fileExists(atPath: candidate.path) {
            return candidate
        }
        let base = candidate.deletingPathExtension().lastPathComponent
        let ext = candidate.pathExtension
        var counter = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(base)_\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }
}
