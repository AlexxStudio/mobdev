import SwiftUI

struct ChatView: View {

    let chatName: String
    let session: AuthSession
    let sessionState: SessionState

    @StateObject private var viewModel = ChatViewModel()

    @State private var selectedImage: SelectedImage?
    @State private var retryMessageID: UUID?
    @State private var showRetryAlert = false
    @State private var hasLoaded = false

    @State private var scrollPosition = ScrollPosition(edge: .bottom)
    @State private var isAtBottom = true

    var body: some View {

        VStack(spacing: 0) {

            if viewModel.isLoading && viewModel.messages.isEmpty {

                Spacer()

                ProgressView("Загрузка сообщений...")

                Spacer()

            } else {

                ScrollView {

                    VStack(spacing: 12) {

                        if viewModel.hasMoreMessages &&
                            !viewModel.messages.isEmpty {

                            Button {

                                let firstID =
                                    viewModel.messages.first?.id

                                Task {

                                    await viewModel.loadOlderMessages(
                                        chatName: chatName,
                                        token: session.token
                                    )

                                    if let firstID {

                                        scrollPosition.scrollTo(
                                            id: ChatScrollTarget.server(firstID),
                                            anchor: .top
                                        )
                                    }
                                }

                            } label: {

                                if viewModel.isLoadingOlder {

                                    ProgressView()

                                } else {

                                    Label(
                                        "Загрузить предыдущие сообщения",
                                        systemImage: "arrow.up.circle"
                                    )
                                    .font(.footnote)
                                }
                            }
                            .disabled(
                                viewModel.isLoadingOlder ||
                                viewModel.isLoading
                            )
                            .padding(.vertical, 8)
                        }

                        ForEach(viewModel.messages) { message in

                            messageRow(message)
                                .id(ChatScrollTarget.server(message.id))
                        }

                        ForEach(viewModel.outgoingMessages) { message in

                            outgoingMessageRow(message)
                                .id(ChatScrollTarget.outgoing(message.id))
                        }

                        Color.clear
                            .frame(height: 1)
                            .id(ChatScrollTarget.bottom)
                    }
                    .scrollTargetLayout()
                    .padding()
                }
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .scrollPosition($scrollPosition, anchor: .bottom)
                .onScrollGeometryChange(for: Bool.self) { geometry in

                    geometry.contentSize.height
                        + geometry.contentInsets.bottom
                        - geometry.visibleRect.maxY < 30

                } action: { _, newValue in

                    isAtBottom = newValue
                }
                .onScrollGeometryChange(for: CGSize.self) { geometry in

                    geometry.containerSize

                } action: { oldSize, newSize in

                    guard oldSize.width != newSize.width else {
                        return
                    }

                    if isAtBottom {

                        scrollPosition.scrollTo(edge: .bottom)
                    }
                }
                .onChange(of: viewModel.messages.last?.id) {

                    scrollPosition.scrollTo(edge: .bottom)
                }
                .onChange(of: viewModel.outgoingMessages.count) { oldCount, newCount in

                    if newCount > oldCount {

                        scrollPosition.scrollTo(edge: .bottom)
                    }
                }
            }

            if let error = viewModel.errorMessage {

                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(8)
            }

            Divider()

            HStack(spacing: 12) {

                TextField(
                    "Сообщение",
                    text: $viewModel.messageText,
                    axis: .vertical
                )
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)

                Button {

                    Task {

                        await viewModel.sendMessage(
                            chatName: chatName,
                            username: session.username,
                            token: session.token
                        )
                    }

                } label: {

                    if viewModel.isSending {

                        ProgressView()

                    } else {

                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                    }
                }
                .disabled(
                    viewModel.messageText.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty || viewModel.isSending
                )
                .accessibilityLabel("Отправить сообщение")
            }
            .padding()
        }
        .alert(
            "Повторить отправку?",
            isPresented: $showRetryAlert
        ) {

            Button("Отмена", role: .cancel) {

                retryMessageID = nil
            }

            Button("Повторить") {

                guard let id = retryMessageID else {
                    return
                }

                retryMessageID = nil

                Task {

                    await viewModel.retryMessage(
                        id: id,
                        chatName: chatName,
                        username: session.username,
                        token: session.token
                    )
                }
            }

        } message: {

            Text(
                "Сообщение могло быть доставлено. Повторная отправка может создать дубликат на сервере."
            )
        }
        .fullScreenCover(item: $selectedImage) { image in

            FullImageView(link: image.link)
        }
        .navigationTitle(chatName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {

            ToolbarItem(placement: .topBarTrailing) {

                Button {

                    Task {

                        await viewModel.loadMessages(
                            chatName: chatName,
                            token: session.token
                        )
                    }

                } label: {

                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Обновить сообщения")
            }
        }
        .task {

            guard !hasLoaded else {
                return
            }

            viewModel.restoreDraft(
                username: session.username,
                chatName: chatName,
                sessionState: sessionState
            )

            await viewModel.loadMessages(
                chatName: chatName,
                token: session.token
            )

            if !Task.isCancelled {

                hasLoaded = true
            }
        }
    }

    // MARK: - Исходящее сообщение

    private func outgoingMessageRow(
        _ message: OutgoingMessage
    ) -> some View {

        HStack {

            Spacer(minLength: 50)

            VStack(alignment: .leading, spacing: 8) {

                Text(message.text)

                switch message.status {

                case .sending:

                    HStack(spacing: 6) {

                        ProgressView()

                        Text("Отправляется")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                case .sent:

                    Label(
                        "Отправлено",
                        systemImage: "checkmark"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)

                case .failed:

                    Label(
                        "Не удалось подтвердить отправку",
                        systemImage: "exclamationmark.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(.red)

                    Button("Повторить отправку") {

                        retryMessageID = message.id
                        showRetryAlert = true
                    }
                    .font(.footnote)
                    .disabled(viewModel.isSending)

                    Button("Вернуть в редактор") {

                        viewModel.restoreFailedMessage(
                            id: message.id
                        )
                    }
                    .font(.footnote)
                    .disabled(viewModel.isSending)
                }
            }
            .padding(12)
            .background(Color.blue.opacity(0.15))
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )
        }
    }

    // MARK: - Сообщение с сервера

    private func messageRow(_ message: Message) -> some View {

        let isMine = message.from == session.username

        return HStack {

            if isMine {

                Spacer(minLength: 50)
            }

            VStack(alignment: .leading, spacing: 5) {

                if !isMine {

                    Text(message.from)
                        .font(.caption.bold())
                        .foregroundStyle(.blue)
                }

                if let text = message.data.text?.text {

                    Text(text)
                }

                if let image = message.data.image {

                    let encodedLink = image.link.addingPercentEncoding(
                        withAllowedCharacters: .alphanumerics
                    ) ?? image.link

                    AsyncImage(
                        url: URL(
                            string: "https://faerytea.name/thumb/" +
                            encodedLink
                        )
                    ) { phase in

                        switch phase {

                        case .empty:

                            ProgressView()
                                .frame(width: 200, height: 150)

                        case .success(let loadedImage):

                            loadedImage
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 240)
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 10)
                                )
                                .onTapGesture {

                                    selectedImage = SelectedImage(
                                        link: image.link
                                    )
                                }

                        case .failure:

                            Label(
                                "Не удалось загрузить фото",
                                systemImage: "photo"
                            )
                            .foregroundStyle(.secondary)

                        @unknown default:

                            EmptyView()
                        }
                    }
                }

                HStack(spacing: 5) {

                    Text(message.formattedTime)

                    if isMine {

                        Image(systemName: "checkmark")
                            .accessibilityLabel("Отправлено")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(
                isMine
                ? Color.blue.opacity(0.15)
                : Color.gray.opacity(0.12)
            )
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )

            if !isMine {

                Spacer(minLength: 50)
            }
        }
    }
}

private struct SelectedImage: Identifiable {

    let id = UUID()
    let link: String
}

private enum ChatScrollTarget: Hashable {

    case server(Int)
    case outgoing(UUID)
    case bottom
}
