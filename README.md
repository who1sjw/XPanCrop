# XPanCrop

**Native macOS Hasselblad XPan (65:24) Panoramic Photo Cropping Tool**

[English](README.md) | [简体中文](README.zh-CN.md)

---

**XPanCrop** is a lightweight, native macOS darkroom cropping tool built with SwiftUI, AppKit, CoreImage, and Apple's native RAW decoding engine (`CIRAWFilter` / `ImageIO`). Designed for photographers who love the cinematic **65:24 (2.708:1)** panoramic framing of the Hasselblad XPan / Fujifilm TX-1, it supports mainstream photo formats as well as full-resolution camera RAW files with smooth, interactive crop adjustment.
<img width="2434" height="1550" alt="CleanShot 2026-12-30 at 21 19 08@2x" src="https://github.com/user-attachments/assets/e77415c9-4753-419c-a370-1caeb167dfdd" />

## Features

- **Authentic Hasselblad XPan 65:24 Aspect Ratio**
  - Automatically applies the exact **65:24** (`2.708:1`) panoramic crop upon import.
  - Also includes **Vertical XPan (24:65)**, **2.39:1 CinemaScope**, **21:9**, **16:9**, **3:2**, and **Freeform** presets.
- **Native JPG & Camera RAW Support**
  - **Standard formats**: `JPG / JPEG`, `HEIC / HEIF`, `PNG`, `TIFF`, `WebP`, `BMP`, `GIF`
  - **Camera RAW formats**: `DNG`, `ARW` (Sony), `CR2 / CR3` (Canon), `NEF / NRW` (Nikon), `RAF` (Fujifilm), `ORF` (Olympus / OM System), `RW2` (Panasonic), `PEF` (Pentax), `SRW` (Samsung), `3FR / FFF` (Hasselblad), and other macOS-supported RAW formats.
  - Automatic EXIF orientation handling and camera/lens/exposure metadata readout.
- **Interactive Crop Range Adjustment**
  - Drag inside the viewfinder frame to reposition your composition freely.
  - Drag any of the 4 corner brackets or 4 edge handles to resize while strictly locking the target aspect ratio and clamping within image bounds.
  - Fine horizon straightening (`-15°` to `+15°`) with automatic inscribed scaling (no empty black corners), 90° rotation, and horizontal flip.
  - Composition guides (**Rule of Thirds**, **Golden Ratio**, **Center Cross**, or hidden) and one-key **Clean Preview** (`Space`).
- **Full-Resolution Export & Batch Workflow**
  - Smooth downsampled preview during editing; exports directly from the original / RAW file at full native resolution.
  - Export to **JPEG** (adjustable quality), **PNG**, **16-bit TIFF (LZW)**, or **HEIC**.
  - Optional EXIF & color profile preservation (`Display P3` / `sRGB`) and optional **Darkroom Black** or **Gallery White** matte border.
  - Drag & drop multiple photos or an entire folder, adjust each photo independently via the bottom filmstrip, and batch-export all at once.
- **Bilingual UI (English / 简体中文)**
  - Automatically matches macOS system language on first launch, with an instant **`中文 / EN`** switcher in the toolbar and menu bar (persisted across launches, no restart required).

## Requirements

- macOS 14.0 (Sonoma) or later
- Apple Command Line Tools or Xcode (for building from source)

## Build & Run

```bash
# Run unit tests
swift test

# Build release binary and package dist/XPanCrop.app
chmod +x scripts/build_app.sh
./scripts/build_app.sh

# Launch the app
open dist/XPanCrop.app
```

You can drag `dist/XPanCrop.app` into `/Applications` to open JPG/RAW files directly from Finder via **Open With → XPanCrop**.

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘O` | Open photos or folder |
| `⌘E` | Export current photo |
| `⇧⌘E` | Batch export all loaded photos |
| `Space` | Toggle clean cropped preview |
| `Arrow Keys` / `⇧ + Arrows` | Nudge / fast-move crop frame |
| `G` | Cycle composition grid overlay |
| `R` | Reset crop & rotation |
| `[` / `]` | Rotate 90° counter-clockwise / clockwise |
| `⌘[` / `⌘]` | Previous / next photo in filmstrip |
| `⌘1` / `⌘2` / `⌘0` | XPan 65:24 / Vertical XPan 24:65 / Free ratio |

## Project Structure

```text
XPanCrop/
├── Package.swift
├── Sources/XPanCrop/
│   ├── XPanCropApp.swift          # App lifecycle, menus, Open With handling
│   ├── Models/
│   │   ├── AspectRatioPreset.swift
│   │   ├── CropState.swift        # Normalized crop math, handle resizing & straightening
│   │   ├── Localization.swift     # Instant EN / 简体中文 bilingual UI strings
│   │   ├── PhotoItem.swift
│   │   └── AppViewModel.swift
│   ├── Services/
│   │   ├── ImageLoader.swift      # Native RAW / JPG decoding & EXIF extraction
│   │   └── ImageExporter.swift    # Full-resolution CoreImage & CoreGraphics export pipeline
│   └── Views/
│       ├── ContentView.swift
│       ├── CropCanvasView.swift   # Interactive viewfinder overlay & 8-handle gestures
│       ├── InspectorPanel.swift
│       ├── FilmstripView.swift
│       └── EmptyDropView.swift
├── Tests/XPanCropTests/
│   └── CropMathTests.swift        # Swift Testing suite for crop math & end-to-end export
├── Resources/Info.plist
└── scripts/
    ├── generate_icon.swift        # Procedural macOS AppIcon.icns generator
    └── build_app.sh               # Release build, icon packaging & ad-hoc signing
```

## License

MIT License — see [LICENSE](LICENSE) for details.
