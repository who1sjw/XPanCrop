import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    private let accentColor = Color(red: 0.95, green: 0.68, blue: 0.22)

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar

                if let photo = viewModel.currentPhoto, let cropBinding = viewModel.bindingForCurrentCropState() {
                    HStack(spacing: 0) {
                        VStack(spacing: 0) {
                            CropCanvasView(
                                photo: photo,
                                cropState: cropBinding,
                                gridMode: viewModel.gridMode,
                                isPreviewingClean: viewModel.isPreviewingClean,
                                language: viewModel.language
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                            if viewModel.photos.count > 1 {
                                FilmstripView(viewModel: viewModel)
                            }
                        }

                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 1)

                        InspectorPanel(
                            viewModel: viewModel,
                            photo: photo,
                            cropState: cropBinding
                        )
                    }
                } else {
                    EmptyDropView(isTargeted: viewModel.isDropTargeted, language: viewModel.language) {
                        viewModel.openPhotosPanel()
                    }
                }
            }

            // Loading / Exporting HUD
            if viewModel.isLoading || viewModel.isExporting {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    VStack(spacing: 12) {
                        if viewModel.isExporting {
                            ProgressView(value: viewModel.exportProgress)
                                .progressViewStyle(.linear)
                                .frame(width: 200)
                                .tint(accentColor)
                            Text(viewModel.l10n.exportingFullRes)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                        } else {
                            ProgressView()
                                .controlSize(.regular)
                                .tint(accentColor)
                            Text(viewModel.loadingStatus.isEmpty ? viewModel.l10n.loadingPhotosFallback : viewModel.loadingStatus)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 20)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.12), lineWidth: 1))
                }
            }

            // Toast notification
            if let toast = viewModel.toast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(toast.isError ? Color.red : accentColor)
                        Text(toast.text)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(red: 0.14, green: 0.15, blue: 0.17).opacity(0.96), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1))
                    .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)
                    .padding(.bottom, viewModel.photos.count > 1 ? 104 : 24)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(.easeOut(duration: 0.2), value: viewModel.toast)
            }
        }
        .preferredColorScheme(.dark)
        .onDrop(of: [.fileURL], isTargeted: $viewModel.isDropTargeted) { providers in
            handleFileDrop(providers)
        }
        .background(KeyboardShortcutMonitor(viewModel: viewModel))
    }

    // MARK: - Top Toolbar

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .strokeBorder(accentColor, lineWidth: 1.5)
                    .frame(width: 24, height: 9)
                Text("XPanCrop")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                if let photo = viewModel.currentPhoto {
                    Text("·")
                        .foregroundStyle(.white.opacity(0.3))
                    Text(photo.metadata.fileName)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if photo.metadata.isRAW {
                        Text(photo.metadata.formatLabel)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(accentColor)
                    }
                }
            }

            Spacer()

            // Instant Bilingual Switcher (中文 / EN)
            HStack(spacing: 2) {
                ForEach(AppLanguage.allCases) { lang in
                    let isSelected = viewModel.language == lang
                    Button {
                        viewModel.language = lang
                    } label: {
                        Text(lang.shortLabel)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(
                                isSelected ? accentColor.opacity(0.24) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 4.5)
                            )
                            .foregroundStyle(isSelected ? accentColor : .white.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
            .help(viewModel.l10n.switchLanguageHelp)

            if viewModel.currentPhoto != nil {
                // Clean preview toggle
                Button {
                    viewModel.isPreviewingClean.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.isPreviewingClean ? "eye.fill" : "eye")
                        Text(viewModel.isPreviewingClean ? viewModel.l10n.exitPreview : viewModel.l10n.cleanPreview)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        viewModel.isPreviewingClean ? accentColor.opacity(0.22) : Color.white.opacity(0.07),
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(viewModel.isPreviewingClean ? accentColor : Color.white.opacity(0.1), lineWidth: 1)
                    )
                    .foregroundStyle(viewModel.isPreviewingClean ? accentColor : .white.opacity(0.88))
                }
                .buttonStyle(.plain)
                .help(viewModel.l10n.cleanPreviewHelp)
            }

            Button {
                viewModel.openPhotosPanel()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus.rectangle.on.folder")
                    Text(viewModel.l10n.importPhotos)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                .foregroundStyle(.white.opacity(0.9))
            }
            .buttonStyle(.plain)

            if viewModel.currentPhoto != nil {
                Button {
                    viewModel.exportCurrentPhoto()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                        Text(viewModel.l10n.exportShort)
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(accentColor, in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isExporting)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .background(Color(red: 0.085, green: 0.088, blue: 0.096))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
        }
    }

    // MARK: - Drag & Drop Handler

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        let validProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !validProviders.isEmpty else { return false }

        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for provider in validProviders {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                } else if let url = item as? URL {
                    lock.lock()
                    urls.append(url)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            viewModel.loadURLs(urls)
        }
        return true
    }
}

// MARK: - Local Keyboard Monitor (Arrow Nudge, Space Preview, Rotate, Grid)

private struct KeyboardShortcutMonitor: NSViewRepresentable {
    @ObservedObject var viewModel: AppViewModel

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.startMonitoring()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.viewModel = viewModel
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.stopMonitoring()
    }

    final class Coordinator {
        var viewModel: AppViewModel
        private var monitor: Any?

        init(viewModel: AppViewModel) {
            self.viewModel = viewModel
        }

        func startMonitoring() {
            stopMonitoring()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                // Don't hijack typing in panels/text fields
                if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView {
                    return event
                }
                let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])

                // Arrow keys for precise crop positioning
                if mods.isEmpty || mods == .shift {
                    let step: CGFloat = mods.contains(.shift) ? 0.025 : 0.004
                    switch event.keyCode {
                    case 123: // Left
                        Task { @MainActor in self.viewModel.nudgeCrop(dx: -step, dy: 0) }
                        return nil
                    case 124: // Right
                        Task { @MainActor in self.viewModel.nudgeCrop(dx: step, dy: 0) }
                        return nil
                    case 126: // Up
                        Task { @MainActor in self.viewModel.nudgeCrop(dx: 0, dy: -step) }
                        return nil
                    case 125: // Down
                        Task { @MainActor in self.viewModel.nudgeCrop(dx: 0, dy: step) }
                        return nil
                    default:
                        break
                    }
                }

                if mods.isEmpty {
                    switch event.charactersIgnoringModifiers?.lowercased() {
                    case " ":
                        Task { @MainActor in self.viewModel.isPreviewingClean.toggle() }
                        return nil
                    case "g":
                        Task { @MainActor in self.viewModel.cycleGridMode() }
                        return nil
                    case "r":
                        Task { @MainActor in self.viewModel.resetCurrentPhoto() }
                        return nil
                    case "[":
                        Task { @MainActor in self.viewModel.rotateQuarterTurn(clockwise: false) }
                        return nil
                    case "]":
                        Task { @MainActor in self.viewModel.rotateQuarterTurn(clockwise: true) }
                        return nil
                    default:
                        break
                    }
                }

                return event
            }
        }

        func stopMonitoring() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}
