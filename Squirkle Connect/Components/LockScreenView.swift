import SwiftUI
import LocalAuthentication

/// Covers the app while Face ID / passcode is required
struct LockScreenView: View {
    let onUnlock: () -> Void

    @State private var message: String?
    @State private var isAuthenticating: Bool = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.cider)

                Text("Squirkle Connect is locked")
                    .font(.headline)

                Button {
                    authenticate()
                } label: {
                    Label("Unlock", systemImage: "faceid")
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.cider)
                .disabled(isAuthenticating)

                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }
            }
        }
        .onAppear {
            authenticate()
        }
    }

    private func authenticate() {
        guard !isAuthenticating else { return }

        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            message = error?.localizedDescription ?? "Authentication is unavailable on this device."
            return
        }

        isAuthenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Squirkle Connect") { success, authError in
            DispatchQueue.main.async {
                isAuthenticating = false

                if success {
                    onUnlock()
                } else if let authError {
                    message = authError.localizedDescription
                }
            }
        }
    }
}
