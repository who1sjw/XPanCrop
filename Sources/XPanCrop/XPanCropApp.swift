import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: AppViewModel?
    var pendingURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let vm = viewModel {
            Task { @MainActor in
                vm.loadURLs(urls)
            }
        } else {
            pendingURLs.append(contentsOf: urls)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct XPanCropApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("XPanCrop") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 960, minHeight: 620)
                .onAppear {
                    appDelegate.viewModel = viewModel
                    if !appDelegate.pendingURLs.isEmpty {
                        let urls = appDelegate.pendingURLs
                        appDelegate.pendingURLs.removeAll()
                        viewModel.loadURLs(urls)
                    }
                    // Also handle file paths passed via CLI arguments
                    let cliURLs = CommandLine.arguments.dropFirst()
                        .filter { !$0.hasPrefix("-") }
                        .map { URL(fileURLWithPath: $0) }
                        .filter { FileManager.default.fileExists(atPath: $0.path) }
                    if !cliURLs.isEmpty && viewModel.photos.isEmpty {
                        viewModel.loadURLs(cliURLs)
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1220, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(viewModel.l10n.menuImportPhotos) {
                    viewModel.openPhotosPanel()
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button(viewModel.l10n.menuExportCurrent) {
                    viewModel.exportCurrentPhoto()
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button(viewModel.l10n.menuBatchExport) {
                    viewModel.batchExportAllPhotos()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(viewModel.photos.isEmpty)
            }

            CommandMenu(viewModel.l10n.menuCrop) {
                Button(viewModel.l10n.menuXPanHorizontal) {
                    viewModel.setPreset(.xpan)
                }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button(viewModel.l10n.menuXPanVertical) {
                    viewModel.setPreset(.xpanVertical)
                }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button(viewModel.l10n.menuFreeRatio) {
                    viewModel.setPreset(.free)
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Divider()

                Button(viewModel.l10n.menuCenterCrop) {
                    viewModel.centerCrop()
                }
                .disabled(viewModel.currentPhoto == nil)

                Button(viewModel.l10n.menuResetCrop) {
                    viewModel.resetCurrentPhoto()
                }
                .disabled(viewModel.currentPhoto == nil)

                Divider()

                Button(viewModel.l10n.menuPrevPhoto) {
                    viewModel.selectPreviousPhoto()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(viewModel.photos.count <= 1)

                Button(viewModel.l10n.menuNextPhoto) {
                    viewModel.selectNextPhoto()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(viewModel.photos.count <= 1)

                Divider()

                Menu(viewModel.l10n.menuLanguage) {
                    ForEach(AppLanguage.allCases) { lang in
                        Button {
                            viewModel.language = lang
                        } label: {
                            if viewModel.language == lang {
                                Label(lang.menuLabel, systemImage: "checkmark")
                            } else {
                                Text(lang.menuLabel)
                            }
                        }
                    }
                }
            }
        }
    }
}
