import SwiftUI

struct EmptyDropView: View {
    let isTargeted: Bool
    let language: AppLanguage
    let onOpen: () -> Void

    private let accentColor = Color(red: 0.95, green: 0.68, blue: 0.22)
    private var l10n: L10n { L10n(lang: language) }

    var body: some View {
        ZStack {
            Color(red: 0.065, green: 0.068, blue: 0.075)
                .ignoresSafeArea()

            VStack(spacing: 22) {
                // Iconic XPan 65:24 viewfinder illustration
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(
                            isTargeted ? accentColor : Color.white.opacity(0.22),
                            style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.25, dash: isTargeted ? [] : [8, 5])
                        )
                        .frame(width: 260, height: 96)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isTargeted ? accentColor.opacity(0.08) : Color.white.opacity(0.02))
                        )

                    VStack(spacing: 6) {
                        Text("XPAN  65 : 24")
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .tracking(3)
                            .foregroundStyle(isTargeted ? accentColor : .white.opacity(0.9))
                        Text("PANORAMIC FORMAT")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .tracking(2.5)
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }

                VStack(spacing: 8) {
                    Text(l10n.dropPromptTitle)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))

                    Text(l10n.dropPromptSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 480)
                }

                Button(action: onOpen) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle.angled")
                        Text(l10n.selectPhotosOrFolder)
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
                .foregroundStyle(.black)

                HStack(spacing: 20) {
                    featureHint(icon: "crop", text: l10n.hintDragCrop)
                    featureHint(icon: "camera.aperture", text: l10n.hintRawDecode)
                    featureHint(icon: "square.stack.3d.up", text: l10n.hintBatchExport)
                }
                .padding(.top, 10)
            }
            .padding(40)
        }
    }

    private func featureHint(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(accentColor.opacity(0.85))
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.55))
        }
    }
}
