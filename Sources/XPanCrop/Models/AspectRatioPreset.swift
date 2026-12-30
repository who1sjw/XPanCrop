import Foundation
import CoreGraphics

enum AspectRatioPreset: String, CaseIterable, Identifiable, Hashable {
    case xpan = "xpan"
    case xpanVertical = "xpanVertical"
    case cinemascope = "cinemascope"
    case ultraWide21x9 = "ultraWide21x9"
    case wide16x9 = "wide16x9"
    case classic3x2 = "classic3x2"
    case free = "free"

    var id: String { rawValue }

    var displayName: String { displayName(in: .zhHans) }

    func displayName(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.xpan, _): return "XPan"
        case (.xpanVertical, .zhHans): return "XPan 竖构图"
        case (.xpanVertical, .en): return "XPan Vertical"
        case (.cinemascope, .zhHans): return "宽银幕"
        case (.cinemascope, .en): return "Cinema"
        case (.ultraWide21x9, _): return "21:9"
        case (.wide16x9, _): return "16:9"
        case (.classic3x2, _): return "3:2"
        case (.free, .zhHans): return "自由比例"
        case (.free, .en): return "Freeform"
        }
    }

    var badgeText: String {
        switch self {
        case .xpan: return "65:24"
        case .xpanVertical: return "24:65"
        case .cinemascope: return "2.39:1"
        case .ultraWide21x9: return "21:9"
        case .wide16x9: return "16:9"
        case .classic3x2: return "3:2"
        case .free: return "FREE"
        }
    }

    func subtitle(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.xpan, .zhHans): return "Hasselblad XPan 经典宽幅 (65×24mm)"
        case (.xpan, .en): return "Classic Hasselblad XPan Panoramic (65×24mm)"
        case (.xpanVertical, .zhHans): return "Hasselblad XPan 竖拍画幅 (24×65mm)"
        case (.xpanVertical, .en): return "Vertical Hasselblad XPan Portrait (24×65mm)"
        case (.cinemascope, .zhHans): return "电影宽银幕变形画幅 (2.39:1)"
        case (.cinemascope, .en): return "Anamorphic CinemaScope Widescreen (2.39:1)"
        case (.ultraWide21x9, .zhHans): return "超宽屏画幅 (21:9)"
        case (.ultraWide21x9, .en): return "Ultra-Wide Aspect Ratio (21:9)"
        case (.wide16x9, .zhHans): return "高清宽屏画幅 (16:9)"
        case (.wide16x9, .en): return "HD Widescreen Aspect Ratio (16:9)"
        case (.classic3x2, .zhHans): return "经典 35mm 全画幅 (3:2)"
        case (.classic3x2, .en): return "Classic 35mm Full-Frame (3:2)"
        case (.free, .zhHans): return "无比例限制，自由调整四边"
        case (.free, .en): return "Unconstrained freeform crop"
        }
    }

    /// Width / Height ratio, or nil for free crop.
    var ratio: CGFloat? {
        switch self {
        case .xpan: return 65.0 / 24.0
        case .xpanVertical: return 24.0 / 65.0
        case .cinemascope: return 2.39
        case .ultraWide21x9: return 21.0 / 9.0
        case .wide16x9: return 16.0 / 9.0
        case .classic3x2: return 3.0 / 2.0
        case .free: return nil
        }
    }
}

enum GridOverlayMode: String, CaseIterable, Identifiable {
    case thirds = "thirds"
    case golden = "golden"
    case center = "center"
    case none = "none"

    var id: String { rawValue }

    func displayName(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.thirds, .zhHans): return "三分线"
        case (.thirds, .en): return "Rule of Thirds"
        case (.golden, .zhHans): return "黄金分割"
        case (.golden, .en): return "Golden Ratio"
        case (.center, .zhHans): return "中心线"
        case (.center, .en): return "Center Cross"
        case (.none, .zhHans): return "隐藏网格"
        case (.none, .en): return "None"
        }
    }
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case jpeg = "jpg"
    case png = "png"
    case tiff = "tiff"
    case heic = "heic"

    var id: String { rawValue }

    func displayName(in language: AppLanguage) -> String {
        switch self {
        case .jpeg: return "JPEG (.jpg)"
        case .png: return "PNG (.png)"
        case .tiff: return "TIFF 16-bit (.tiff)"
        case .heic: return "HEIC (.heic)"
        }
    }

    var fileExtension: String { rawValue }

    var supportsQuality: Bool {
        self == .jpeg || self == .heic
    }
}

enum FrameBorderStyle: String, CaseIterable, Identifiable {
    case none = "none"
    case blackMatte = "blackMatte"
    case whiteMatte = "whiteMatte"

    var id: String { rawValue }

    func displayName(in language: AppLanguage) -> String {
        switch (self, language) {
        case (.none, .zhHans): return "无边框"
        case (.none, .en): return "None"
        case (.blackMatte, .zhHans): return "暗房黑边"
        case (.blackMatte, .en): return "Black Matte"
        case (.whiteMatte, .zhHans): return "画廊白边"
        case (.whiteMatte, .en): return "White Matte"
        }
    }
}
