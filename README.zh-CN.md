# XPanCrop

**macOS 原生 Hasselblad XPan（65:24）宽幅照片裁切工具**

[English](README.md) | [简体中文](README.zh-CN.md)

---

**XPanCrop** 是一款专为 macOS 摄影师打造的轻量级原生暗房裁切工具，基于 SwiftUI、AppKit、CoreImage 与 Apple 原生 RAW 解码引擎（`CIRAWFilter` / `ImageIO`）开发。致敬 Hasselblad XPan / Fujifilm TX-1 经典的 **`65:24`（`2.708:1`）** 宽幅胶片比例，支持 JPG、HEIC 及主流相机全分辨率 RAW 文件导入与流畅交互裁切。
<img width="2440" height="1558" alt="CleanShot 2026-12-30 at 21 21 12@2x" src="https://github.com/user-attachments/assets/cf4eadbd-dd49-4078-a44c-db008d8a2d0d" />

## 核心功能

- **经典 Hasselblad XPan 65:24 画幅**
  - 导入照片即默认套用精确的 **`65:24`**（`2.708:1`）全景宽幅比例。
  - 同时内置 **XPan 竖构图（24:65）**、**2.39:1 宽银幕**、**21:9**、**16:9**、**3:2** 以及 **自由比例** 预设。
- **主流照片与相机 RAW 原生支持**
  - **常规格式**：`JPG / JPEG`、`HEIC / HEIF`、`PNG`、`TIFF`、`WebP`、`BMP`、`GIF`
  - **相机 RAW**：`DNG`、`ARW`（Sony）、`CR2 / CR3`（Canon）、`NEF / NRW`（Nikon）、`RAF`（Fujifilm）、`ORF`（Olympus / OM System）、`RW2`（Panasonic）、`PEF`（Pentax）、`SRW`（Samsung）、`3FR / FFF`（Hasselblad）等 macOS 原生支持的 RAW 格式。
  - 自动校正 EXIF 拍摄方向，并在右侧面板读取相机型号、镜头、焦段与曝光参数。
- **自由调整裁切范围与构图**
  - **拖动裁切框内部**自由平移构图位置。
  - **拖动四角或四边控制点**缩放裁切范围，严格锁定目标画幅比例并防止越界。
  - 支持**水平微调（`-15° ~ +15°`）**并自动内接缩放防止黑角，支持 90° 旋转与水平翻转。
  - 提供**三分线 / 黄金分割 / 中心线**构图参考线，以及一键**纯净成片预览**（空格键）。
- **全分辨率高质量导出与批量处理**
  - 编辑时采用高速预览确保丝滑拖动，导出时从原图 / RAW **全分辨率重新渲染**。
  - 支持导出 **JPEG**（可调压缩画质）、**PNG**、**TIFF 16-bit（LZW 无损）**、**HEIC**。
  - 可选保留原始 EXIF 元数据与色彩配置（`Display P3` / `sRGB`），支持添加**暗房黑边**或**画廊白边**装裱。
  - 支持一次拖入多张照片或整个文件夹，通过底部胶片条逐张调整裁切范围后一键批量导出。
- **内置中英文双语切换（简体中文 / English）**
  - 首次启动自动跟随 macOS 系统语言，顶部工具栏与菜单栏均支持一键实时切换 **`中文 / EN`**，自动记住偏好且无需重启应用。

## 运行环境

- macOS 14.0（Sonoma）或更高版本
- Apple Command Line Tools 或 Xcode（从源码构建时）

## 构建与使用

```bash
# 运行单元测试
swift test

# 编译 Release 版本并打包 dist/XPanCrop.app
chmod +x scripts/build_app.sh
./scripts/build_app.sh

# 启动应用
open dist/XPanCrop.app
```

可以将 `dist/XPanCrop.app` 拖入 `/Applications`（应用程序）文件夹，之后即可在访达中右键任意 JPG / RAW 照片，选择「打开方式 → XPanCrop」直接裁切。

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| `⌘O` | 导入照片或文件夹 |
| `⌘E` | 导出当前照片 |
| `⇧⌘E` | 批量导出全部照片 |
| `空格键` | 切换纯净成片预览 |
| `方向键` / `⇧ + 方向键` | 微调 / 快速移动裁切框 |
| `G` | 切换构图辅助线 |
| `R` | 重置当前裁切与旋转 |
| `[` / `]` | 逆时针 / 顺时针旋转 90° |
| `⌘[` / `⌘]` | 切换上一张 / 下一张照片 |
| `⌘1` / `⌘2` / `⌘0` | XPan 65:24 / XPan 竖构图 / 自由比例 |

## 项目结构

```text
XPanCrop/
├── Package.swift
├── Sources/XPanCrop/
│   ├── XPanCropApp.swift          # 应用入口、菜单栏与「打开方式」处理
│   ├── Models/
│   │   ├── AspectRatioPreset.swift
│   │   ├── CropState.swift        # 归一化裁切数学、控制点缩放与水平校正
│   │   ├── Localization.swift     # 内置中英文双语实时切换文本表
│   │   ├── PhotoItem.swift
│   │   └── AppViewModel.swift
│   ├── Services/
│   │   ├── ImageLoader.swift      # 原生 RAW / JPG 解码与 EXIF 提取
│   │   └── ImageExporter.swift    # 全分辨率 CoreImage / CoreGraphics 导出管线
│   └── Views/
│       ├── ContentView.swift
│       ├── CropCanvasView.swift   # 交互式取景框与 8 控制点手势画布
│       ├── InspectorPanel.swift
│       ├── FilmstripView.swift
│       └── EmptyDropView.swift
├── Tests/XPanCropTests/
│   └── CropMathTests.swift        # Swift Testing 裁切数学与端到端导出测试
├── Resources/Info.plist
└── scripts/
    ├── generate_icon.swift        # macOS AppIcon.icns 图标生成脚本
    └── build_app.sh               # Release 编译、打包与 ad-hoc 签名脚本
```

## 开源协议

MIT License — 详见 [LICENSE](LICENSE)。
