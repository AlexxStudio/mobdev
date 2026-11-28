import SwiftUI

struct FullImageView: View {

    let link: String

    @Environment(\.dismiss) private var dismiss

    @State private var reloadID = UUID()
    @State private var scale: CGFloat = 1
    @GestureState private var magnification: CGFloat = 1

    private var imageURL: URL? {
        let encodedLink = link.addingPercentEncoding(
            withAllowedCharacters: .alphanumerics
        ) ?? link

        return URL(
            string: "https://faerytea.name/img/" + encodedLink
        )
    }

    var body: some View {

        ZStack(alignment: .topTrailing) {

            Color.black
                .ignoresSafeArea()

            AsyncImage(url: imageURL) { phase in

                switch phase {

                case .empty:

                    ProgressView()
                        .tint(.white)

                case .success(let image):

                    image
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(
                            min(max(scale * magnification, 1), 5)
                        )
                        .gesture(
                            MagnifyGesture()
                                .updating($magnification) {
                                    value, state, _ in

                                    state = value.magnification
                                }
                                .onEnded { value in

                                    scale = min(
                                        max(
                                            scale * value.magnification,
                                            1
                                        ),
                                        5
                                    )
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation {
                                scale = scale > 1 ? 1 : 2
                            }
                        }

                case .failure:

                    VStack(spacing: 16) {

                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)

                        Text("Не удалось загрузить фото")

                        Button("Повторить") {
                            reloadID = UUID()
                        }
                        .buttonStyle(.borderedProminent)

                    }
                    .foregroundStyle(.white)

                @unknown default:

                    EmptyView()

                }

            }
            .id(reloadID)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.white)
            }
            .accessibilityLabel("Закрыть фотографию")
            .padding()

        }

    }

}
