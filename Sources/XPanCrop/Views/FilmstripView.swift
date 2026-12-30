import SwiftUI

struct FilmstripView: View {
    @ObservedObject var viewModel: AppViewModel

    private let accentColor = Color(red: 0.95, green: 0.68, blue: 0.22)

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(viewModel.photos) { item in
                        let isSelected = item.id == viewModel.selectedPhotoID
                        ZStack(alignment: .topTrailing) {
                            VStack(spacing: 4) {
                                ZStack(alignment: .bottomLeading) {
                                    Image(nsImage: item.thumbnailImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 84, height: 52)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 5))

                                    if item.metadata.isRAW {
                                        Text("RAW")
                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 3))
                                            .foregroundStyle(accentColor)
                                            .padding(3)
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(isSelected ? accentColor : Color.white.opacity(0.14), lineWidth: isSelected ? 2 : 1)
                                )

                                Text(item.metadata.fileName)
                                    .font(.system(size: 10))
                                    .foregroundStyle(isSelected ? .white : .white.opacity(0.55))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(width: 84)
                            }
                            .onTapGesture {
                                viewModel.selectedPhotoID = item.id
                            }

                            Button {
                                viewModel.removePhoto(item.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.85), .black.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                            .offset(x: 4, y: -4)
                            .opacity(isSelected ? 1 : 0.45)
                        }
                        .id(item.id)
                    }

                    // Quick add more button
                    Button {
                        viewModel.openPhotosPanel()
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 52, height: 52)
                                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                        .foregroundStyle(.white.opacity(0.2))
                                )
                            Text(viewModel.l10n.addShort)
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .onChange(of: viewModel.selectedPhotoID) { _, newID in
                if let newID {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(newID, anchor: .center)
                    }
                }
            }
        }
        .frame(height: 88)
        .background(Color(red: 0.085, green: 0.088, blue: 0.096))
        .overlay(alignment: .top) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
        }
    }
}
