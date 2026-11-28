import SwiftUI

struct ChatListView: View {

    let session: AuthSession
    let sessionState: SessionState
    let onLogout: () -> Void

    @Environment(\.verticalSizeClass)
    private var verticalSizeClass

    @StateObject private var viewModel = ChatListViewModel()

    @State private var selectedChat: String?
    @State private var hasLoaded = false

    var body: some View {

        GeometryReader { geometry in

            let isLandscape = verticalSizeClass == .compact

            let showList =
                isLandscape || selectedChat == nil

            let showChat =
                isLandscape || selectedChat != nil

            let listWidth = isLandscape
                ? geometry.size.width * 0.38
                : geometry.size.width

            let chatWidth = isLandscape
                ? max(1, geometry.size.width - listWidth - 1)
                : geometry.size.width

            ZStack(alignment: .topLeading) {

                // Список чатов

                NavigationStack {

                    chatList
                        .navigationTitle("Чаты")
                        .navigationBarTitleDisplayMode(
                            isLandscape ? .inline : .large
                        )
                        .toolbar {

                            ToolbarItem(placement: .topBarLeading) {

                                Button("Выйти", role: .destructive) {

                                    onLogout()
                                }
                            }

                            ToolbarItem(placement: .topBarTrailing) {

                                Button {

                                    Task {

                                        await loadChats()
                                    }

                                } label: {

                                    Image(systemName: "arrow.clockwise")
                                }
                                .accessibilityLabel("Обновить чаты")
                            }
                        }
                        .toolbarBackground(
                            Color(uiColor: .systemGroupedBackground),
                            for: .navigationBar
                        )
                        .toolbarBackground(
                            .visible,
                            for: .navigationBar
                        )
                }
                .frame(width: listWidth)
                .opacity(showList ? 1 : 0)
                .allowsHitTesting(showList)
                .accessibilityHidden(!showList)

                // Разделитель

                if isLandscape {

                    Rectangle()
                        .fill(Color(uiColor: .separator))
                        .frame(width: 1)
                        .position(
                            x: listWidth + 0.5,
                            y: geometry.size.height / 2
                        )
                }

                // Открытый чат

                NavigationStack {

                    if let selectedChat {

                        ChatView(
                            chatName: selectedChat,
                            session: session,
                            sessionState: sessionState
                        )
                        .id(selectedChat)
                        .toolbar {

                            ToolbarItem(placement: .topBarLeading) {

                                Button {

                                    self.selectedChat = nil

                                } label: {

                                    if isLandscape {

                                        Image(systemName: "xmark")

                                    } else {

                                        Label(
                                            "Чаты",
                                            systemImage: "chevron.left"
                                        )
                                    }
                                }
                                .accessibilityLabel("Закрыть чат")
                            }
                        }

                    } else {

                        ContentUnavailableView(
                            "Выберите чат",
                            systemImage: "bubble.left.and.bubble.right"
                        )
                    }
                }
                .frame(
                    width: chatWidth,
                    height: geometry.size.height
                )
                .position(
                    x: isLandscape
                        ? listWidth + 1 + chatWidth / 2
                        : chatWidth / 2,
                    y: geometry.size.height / 2
                )
                .opacity(showChat ? 1 : 0)
                .allowsHitTesting(showChat)
                .accessibilityHidden(!showChat)
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height
            )
            .background {

                if isLandscape {

                    HStack(spacing: 0) {

                        Color(uiColor: .systemGroupedBackground)
                            .frame(
                                width: listWidth
                                    + geometry.safeAreaInsets.leading
                            )

                        Color(uiColor: .systemBackground)
                    }
                    .ignoresSafeArea(.container)

                } else {

                    Color(
                        uiColor: selectedChat == nil
                            ? .systemGroupedBackground
                            : .systemBackground
                    )
                    .ignoresSafeArea(.container)
                }
            }
        }
        .task {

            guard !hasLoaded else {
                return
            }

            await loadChats()

            if !Task.isCancelled {

                hasLoaded = true
            }
        }
    }

    // MARK: - Список чатов

    private var chatList: some View {

        Group {

            if viewModel.isLoading && viewModel.chats.isEmpty {

                ProgressView("Загрузка чатов...")

            } else if let error = viewModel.errorMessage,
                      viewModel.chats.isEmpty {

                VStack(spacing: 16) {

                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle)
                        .foregroundStyle(.orange)

                    Text(error)
                        .multilineTextAlignment(.center)

                    Button("Повторить") {

                        Task {

                            await loadChats()
                        }
                    }
                }
                .padding()

            } else if viewModel.chats.isEmpty {

                ContentUnavailableView(
                    "Нет чатов",
                    systemImage: "bubble.left.and.bubble.right"
                )

            } else {

                List(viewModel.chats) { chat in

                    Button {

                        selectedChat = chat.name

                    } label: {

                        HStack(spacing: 12) {

                            Image(
                                systemName: chat.type == .channel
                                    ? "person.3.fill"
                                    : "person.crop.circle.fill"
                            )
                            .font(.system(size: 28))
                            .foregroundStyle(.blue)
                            .frame(width: 40)

                            Text(chat.name)
                                .foregroundStyle(.primary)

                            Spacer()

                            if selectedChat == chat.name {

                                Image(systemName: "checkmark")
                                    .foregroundStyle(.blue)

                            } else {

                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(
                        selectedChat == chat.name
                            ? Color.blue.opacity(0.15)
                            : Color.clear
                    )
                }
                .refreshable {

                    await loadChats()
                }
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .background(
            Color(uiColor: .systemGroupedBackground)
        )
    }

    // MARK: - Загрузка чатов

    private func loadChats() async {

        await viewModel.loadChats(
            token: session.token,
            username: session.username,
            sessionState: sessionState
        )
    }
}
