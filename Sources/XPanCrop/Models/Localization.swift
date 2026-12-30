import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case zhHans = "zh-Hans"
    case en = "en"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .zhHans: return "中文"
        case .en: return "EN"
        }
    }

    var menuLabel: String {
        switch self {
        case .zhHans: return "简体中文"
        case .en: return "English"
        }
    }

    private static let storageKey = "XPanCrop.appLanguage"

    static var initial: AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: storageKey),
           let lang = AppLanguage(rawValue: saved) {
            return lang
        }
        return systemDefault
    }

    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("zh") ? .zhHans : .en
    }

    func persist() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

/// Centralized type-safe localization helper enabling instant in-app Chinese/English switching.
struct L10n {
    let lang: AppLanguage

    private func t(_ zh: String, _ en: String) -> String {
        lang == .zhHans ? zh : en
    }

    // MARK: - Top Bar & Global
    var exitPreview: String { t("退出预览", "Exit Preview") }
    var cleanPreview: String { t("成片预览", "Preview") }
    var cleanPreviewHelp: String { t("隐藏遮罩与控制点，查看最终裁切成片效果 (空格键)", "Hide overlay & handles to preview the final crop (Space)") }
    var importPhotos: String { t("导入照片", "Import") }
    var exportShort: String { t("导出", "Export") }
    var exportingFullRes: String { t("正在以原图全分辨率导出...", "Exporting at full native resolution...") }
    var loadingPhotosFallback: String { t("正在载入照片...", "Loading photos...") }
    var switchLanguageHelp: String { t("切换界面语言（中文 / English）", "Switch UI language (中文 / English)") }

    // MARK: - Empty Drop View
    var dropPromptTitle: String { t("将照片拖放到此处，或点击导入", "Drop photos here, or click to import") }
    var dropPromptSubtitle: String {
        t(
            "原生支持 JPG · HEIC · PNG · TIFF 以及主流相机 RAW（DNG / ARW / CR2 / CR3 / NEF / RAF / ORF / RW2 / 3FR 等）",
            "Native support for JPG · HEIC · PNG · TIFF and major camera RAW formats (DNG / ARW / CR2 / CR3 / NEF / RAF / ORF / RW2 / 3FR, etc.)"
        )
    }
    var selectPhotosOrFolder: String { t("选择照片或文件夹", "Select Photos or Folder") }
    var hintDragCrop: String { t("自由拖动与缩放裁切范围", "Freely drag & resize crop frame") }
    var hintRawDecode: String { t("无损全分辨率 RAW 解码", "Full-resolution native RAW decoding") }
    var hintBatchExport: String { t("支持多图与批量导出", "Multi-photo & batch export") }

    // MARK: - Inspector Sections
    var sectionAspectRatio: String { t("画幅比例", "Aspect Ratio") }
    var xpanTitle: String { t("XPan 全景宽幅", "XPan Panoramic") }
    var xpanSubtitle: String { t("65:24  ·  Hasselblad 经典比例", "65:24  ·  Classic Hasselblad Ratio") }

    var sectionCropAndComp: String { t("裁切范围与构图", "Crop & Composition") }
    var maximizeCrop: String { t("最大范围", "Max Area") }
    var centerCrop: String { t("居中对齐", "Center") }
    var shrinkCrop: String { t("缩小裁切框", "Shrink Frame") }
    var expandCrop: String { t("放大裁切框", "Expand Frame") }
    var straighten: String { t("水平微调", "Straighten") }
    var resetZero: String { t("归零", "Reset") }
    var rotateCCWHelp: String { t("逆时针旋转 90° ([)", "Rotate 90° CCW ([)") }
    var rotateCWHelp: String { t("顺时针旋转 90° (])", "Rotate 90° CW (])") }
    var flipHorizontalHelp: String { t("水平翻转", "Flip Horizontal") }
    var resetAllHelp: String { t("重置裁切与旋转 (R)", "Reset Crop & Rotation (R)") }
    var compositionGrid: String { t("构图辅助线", "Grid Overlay") }
    var frameMatte: String { t("画幅装裱边", "Frame Matte") }

    var sectionExportSettings: String { t("导出设置", "Export Settings") }
    var outputFormat: String { t("输出格式", "Format") }
    var qualityLabel: String { t("压缩画质", "Quality") }
    var preserveMetadata: String { t("保留 EXIF 拍摄信息与色彩配置", "Preserve EXIF & Color Profile") }
    var exportCurrentPhoto: String { t("导出当前照片", "Export Current Photo") }
    func batchExportAll(_ count: Int) -> String {
        t("批量导出全部 (\(count) 张)", "Batch Export All (\(count))")
    }

    var sectionPhotoInfo: String { t("照片与输出信息", "Photo & Output Info") }
    var infoFile: String { t("文件", "File") }
    var infoOriginal: String { t("原图尺寸", "Original") }
    var infoCropped: String { t("裁切输出", "Output") }
    var infoFileSize: String { t("文件大小", "File Size") }
    var infoColorSpace: String { t("色彩空间", "Color") }
    var infoCamera: String { t("相机", "Camera") }
    var infoLens: String { t("镜头", "Lens") }
    var infoExposure: String { t("曝光", "Exposure") }

    // MARK: - Filmstrip
    var addShort: String { t("添加", "Add") }

    // MARK: - Dialogs & Toasts
    var openPanelTitle: String {
        t("选择要裁切的照片（支持 JPG / RAW / HEIC / PNG / TIFF）", "Select Photos to Crop (JPG / RAW / HEIC / PNG / TIFF)")
    }
    var noSupportedFilesToast: String {
        t("未找到支持的照片格式（支持 JPG、RAW、HEIC、PNG、TIFF 等）", "No supported photo formats found (JPG, RAW, HEIC, PNG, TIFF, etc.)")
    }
    func loadingProgress(_ current: Int, _ total: Int, fileName: String? = nil) -> String {
        if let fileName {
            return t("正在解码 \(fileName) (\(current)/\(total))...", "Decoding \(fileName) (\(current)/\(total))...")
        }
        return t("正在解码照片 (\(current)/\(total))...", "Decoding photos (\(current)/\(total))...")
    }
    func partialLoadFailedToast(_ sample: String) -> String {
        t("部分文件无法读取：\(sample)", "Failed to read some files: \(sample)")
    }
    func loadedMultipleToast(_ count: Int) -> String {
        t("已载入 \(count) 张照片，默认套用 XPan 65:24 画幅", "Loaded \(count) photos with XPan 65:24 framing applied")
    }
    var savePanelTitle: String { t("导出裁切后的照片", "Export Cropped Photo") }
    func exportSuccessToast(fileName: String, width: Int, height: Int) -> String {
        t("导出成功：\(fileName)（\(width) × \(height) px）", "Exported: \(fileName) (\(width) × \(height) px)")
    }
    func exportFailedToast(_ message: String) -> String {
        t("导出失败：\(message)", "Export failed: \(message)")
    }
    var batchFolderTitle: String { t("选择批量导出目标文件夹", "Select Destination Folder for Batch Export") }
    var batchFolderPrompt: String { t("导出到此文件夹", "Export Here") }
    func batchExportSuccessToast(count: Int, folderName: String) -> String {
        t("批量导出完成：共 \(count) 张照片已保存至「\(folderName)」", "Batch export complete: \(count) photos saved to \"\(folderName)\"")
    }
    func batchExportPartialToast(succeeded: Int, failed: Int) -> String {
        t("批量导出完成：成功 \(succeeded) 张，失败 \(failed) 张", "Batch export finished: \(succeeded) succeeded, \(failed) failed")
    }

    // MARK: - Menu Bar
    var menuImportPhotos: String { t("导入照片...", "Import Photos...") }
    var menuExportCurrent: String { t("导出当前照片...", "Export Current Photo...") }
    var menuBatchExport: String { t("批量导出全部照片...", "Batch Export All Photos...") }
    var menuCrop: String { t("裁切", "Crop") }
    var menuXPanHorizontal: String { t("XPan 65:24 宽幅", "XPan 65:24 Panoramic") }
    var menuXPanVertical: String { t("XPan 24:65 竖构图", "XPan 24:65 Vertical") }
    var menuFreeRatio: String { t("自由比例", "Freeform") }
    var menuCenterCrop: String { t("居中对齐裁切框", "Center Crop Frame") }
    var menuResetCrop: String { t("重置当前裁切", "Reset Current Crop") }
    var menuPrevPhoto: String { t("上一张照片", "Previous Photo") }
    var menuNextPhoto: String { t("下一张照片", "Next Photo") }
    var menuLanguage: String { t("语言 / Language", "Language / 语言") }
}
