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

    var displayName: String {
        switch self {
        case .xpan: return "XPan"
        case .xpanVertical: return "XPan 竖构图"
        case .cinemascope: return "宽银幕"
        case .ultraWide21x9: return "21:9"
        case .wide16x9: return "16:9"
        case .classic3x2: return "3:2"
        case .free: return "自由比例"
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

    var subtitle: String {
        switch self {
        case .xpan: return "Hasselblad XPan 经典宽幅 (65×24mm)"
        case .xpanVertical: return "Hasselblad XPan 竖拍画幅 (24×65mm)"
        case .cinemascope: return "电影宽银幕变形画幅 (2.39:1)"
        case .ultraWide21x9: return "超宽屏画幅 (21:9)"
        case .wide16x9: return "高清宽屏画幅 (16:9)"
        case .classic3x2: return "经典 35mm 全画幅 (3:2)"
        case .free: return "无比例限制，自由调整四边"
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

    var displayName: String {
        switch self {
        case .thirds: return "三分线"
        case .golden: return "黄金分割"
        case .center: return "中心线"
        case .none: return "隐藏网格"
        }
    }
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case jpeg = "jpg"
    case png = "png"
    case tiff = "tiff"
    case heic = "heic"

    var id: String { rawValue }

    var displayName: String {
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

    var displayName: String {
        switch self {
        case .none: return "无边框"
        case .blackMatte: return "暗房黑边"
        case .whiteMatte: return "画廊白边"
        }
    }
}
