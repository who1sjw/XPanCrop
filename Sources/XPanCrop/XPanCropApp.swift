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
                Button("导入照片...") {
                    viewModel.openPhotosPanel()
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button("导出当前照片...") {
                    viewModel.exportCurrentPhoto()
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button("批量导出全部照片...") {
                    viewModel.batchExportAllPhotos()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(viewModel.photos.isEmpty)
            }

            CommandMenu("裁切") {
                Button("XPan 65:24 宽幅") {
                    viewModel.setPreset(.xpan)
                }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button("XPan 24:65 竖构图") {
                    viewModel.setPreset(.xpanVertical)
                }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Button("自由比例") {
                    viewModel.setPreset(.free)
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(viewModel.currentPhoto == nil)

                Divider()

                Button("居中对齐裁切框") {
                    viewModel.centerCrop()
                }
                .disabled(viewModel.currentPhoto == nil)

                Button("重置当前裁切") {
                    viewModel.resetCurrentPhoto()
                }
                .disabled(viewModel.currentPhoto == nil)

                Divider()

                Button("上一张照片") {
                    viewModel.selectPreviousPhoto()
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(viewModel.photos.count <= 1)

                Button("下一张照片") {
                    viewModel.selectNextPhoto()
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(viewModel.photos.count <= 1)
            }
        }
    }
}
