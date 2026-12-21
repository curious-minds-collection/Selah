import SwiftUI
import AuthenticationServices

/// Optional Sign in with Apple. The identity stays on this device (UserDefaults); there is no server and
/// nothing in the app requires it. Sign-in failures and cancellations are silent.
@Observable @MainActor
final class AccountStore {
    private let defaults = UserDefaults.standard
    private(set) var userID: String?
    private(set) var name: String?
    private(set) var email: String?

    var isSignedIn: Bool { userID != nil }

    init() {
        userID = defaults.string(forKey: "acct.id")
        name = defaults.string(forKey: "acct.name")
        email = defaults.string(forKey: "acct.email")
    }

    func configure(_ request: ASAuthorizationAppleIDRequest) { request.requestedScopes = [.fullName, .email] }

    func handle(_ result: Result<ASAuthorization, Error>) {
        guard case .success(let auth) = result, let cred = auth.credential as? ASAuthorizationAppleIDCredential else { return }
        userID = cred.user
        defaults.set(cred.user, forKey: "acct.id")
        // Apple only returns name and email on the first sign-in, so keep any earlier values.
        if let n = cred.fullName.flatMap({ PersonNameComponentsFormatter().string(from: $0) }), !n.isEmpty {
            name = n; defaults.set(n, forKey: "acct.name")
        }
        if let e = cred.email { email = e; defaults.set(e, forKey: "acct.email") }
    }

    func signOut() {
        userID = nil; name = nil; email = nil
        for k in ["acct.id", "acct.name", "acct.email"] { defaults.removeObject(forKey: k) }
    }

    /// Signs out locally if the user revoked Selah in their Apple ID settings. Works offline; errors are ignored.
    func validate() async {
        guard let id = userID else { return }
        let state = await withCheckedContinuation { cont in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID: id) { s, _ in cont.resume(returning: s) }
        }
        if state == .revoked || state == .notFound { signOut() }
    }
}

struct AccountView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = model.palette
        let account = model.account
        NavigationStack {
            ZStack {
                p.background.ignoresSafeArea()
                VStack(spacing: 18) {
                    Image(systemName: "person.crop.circle").font(.system(size: 56, weight: .light)).foregroundStyle(p.secondary)
                    if account.isSignedIn {
                        Text(account.name ?? "Signed in").font(.system(size: 22, design: .serif)).foregroundStyle(p.text)
                        if let e = account.email { Text(e).font(.system(size: 15)).foregroundStyle(p.secondary) }
                        Button("Sign out") { account.signOut() }.padding(.top, 8).tint(p.text)
                    } else {
                        Text("Sign in (optional)").font(.system(size: 22, design: .serif)).foregroundStyle(p.text)
                        SignInWithAppleButton(.signIn, onRequest: account.configure, onCompletion: account.handle)
                            .signInWithAppleButtonStyle(model.theme == .charcoalDark ? .white : .black)
                            .frame(height: 50).padding(.horizontal, 40).padding(.top, 8)
                    }
                    Text("Selah works fully without an account. Today’s verse, saved verses and reminders stay free, offline and on this device.")
                        .font(.system(size: 14)).multilineTextAlignment(.center).foregroundStyle(p.secondary)
                        .padding(.horizontal, 36).padding(.top, 12)
                    Spacer()
                }
                .padding(.top, 40)
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(model.theme == .charcoalDark ? .dark : .light)
    }
}
