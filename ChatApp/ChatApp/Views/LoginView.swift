import SwiftUI

struct LoginView: View {

    @ObservedObject var auth: AuthViewModel

    @State private var username = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                Spacer(minLength: 40)

                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 65))
                    .foregroundStyle(.blue)
                    .accessibilityHidden(true)

                Text("ChatApp")
                    .font(.largeTitle.bold())

                Text("Войдите в свой аккаунт")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 16) {

                    TextField("Имя пользователя", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding()
                        .background(
                            Color(.secondarySystemBackground)
                        )
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )

                    SecureField("Пароль", text: $password)
                        .textContentType(.password)
                        .padding()
                        .background(
                            Color(.secondarySystemBackground)
                        )
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )
                }

                if let error = auth.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                Button {
                    Task {
                        await auth.login(
                            username: username,
                            password: password
                        )
                    }
                } label: {
                    HStack {
                        if auth.isLoading {
                            ProgressView()
                                .tint(.white)

                            Text("Вход...")
                        } else {
                            Text("Войти")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundStyle(.white)
                    .background(
                        Color.blue.opacity(canLogin ? 1 : 0.5)
                    )
                    .clipShape(
                        RoundedRectangle(cornerRadius: 12)
                    )
                }
                .disabled(!canLogin)

                Spacer(minLength: 20)
            }
            .padding(24)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var canLogin: Bool {
        !username.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty &&
        !password.isEmpty &&
        !auth.isLoading
    }
}
