//
//  AuthenticationView.swift
//  Helpdecks
//
//  Landing / Login / Signup — matched to Main.dc.html, Login.dc.html, Signup.dc.html.
//

import SwiftUI
import AuthenticationServices
import UIKit
import HelpDeskFonts

private enum AuthRoute {
    case login
    case signUp
}

// MARK: - Design tokens (from HTML)

private enum AuthDesign {
    static let brandGreen = Color(red: 34 / 255, green: 179 / 255, blue: 94 / 255)      // #22B35E
    static let buttonGreen = Color(red: 23 / 255, green: 138 / 255, blue: 71 / 255)     // #178A47
    static let deepGreen = Color(red: 14 / 255, green: 107 / 255, blue: 52 / 255)        // #0E6B34
    static let linkGreen = Theme.accent                                                  // lifted for dark mode
    static let ink = Theme.textPrimary                // #102016
    static let muted = Theme.textSecondary             // #5C6B63
    static let label = Theme.textSecondary              // #3B4A42
    static let fieldBg = Theme.surfaceRaised         // #F5F8F6
    static let fieldBorder = Theme.hairline    // #E1E8E3
    static let divider = Theme.hairline         // #E6ECE8
    static let backChip = Theme.surfaceRaised        // #F1F5F2
    static let eyeGray = Theme.textMuted         // #6B7A72
    static let placeholder = Color(red: 138 / 255, green: 151 / 255, blue: 143 / 255)    // #8A978F
}

// MARK: - Landing

struct AuthenticationView: View {
    @State private var authRoute: AuthRoute?
    @State private var socialAuthBusy = false
    @State private var landingError: String?
    @StateObject private var appleSignInCoordinator = LoginAppleSignInCoordinator()
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        landingContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack {
                    AuthDesign.brandGreen
                    AuthBrandDecor(style: .onGreen)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
            .preferredColorScheme(.dark)
            .alert(
                "Sign-in issue",
                isPresented: Binding(
                    get: { landingError != nil },
                    set: { if !$0 { landingError = nil } }
                )
            ) {
                Button("OK", role: .cancel) { landingError = nil }
            } message: {
                Text(landingError ?? "")
            }
            .fullScreenCover(isPresented: Binding(
                get: { authRoute != nil },
                set: { if !$0 { authRoute = nil } }
            )) {
                AuthFormSheet(
                    isLoginMode: authRoute != .signUp,
                    onDismiss: { authRoute = nil },
                    onSwitchToSignUp: { authRoute = .signUp },
                    onSwitchToLogin: { authRoute = .login }
                )
                .id(authRoute)
                .environmentObject(authViewModel)
            }
    }

    private var landingContent: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 40)

            VStack(spacing: 14) {
                Image("HelpdeskMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .frame(width: 68, height: 68)
                    .accessibilityLabel("Helpdesk")

                Text("Helpdesk")
                    .font(authFont(42, weight: .heavy))
                    .tracking(-1)
                    .foregroundStyle(.white)

                Text("Reach out to your community.")
                    .font(authFont(17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.95))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 260)
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 36)

            VStack(spacing: 12) {
                Button {
                    authRoute = .signUp
                } label: {
                    Text("Create account")
                        .font(authFont(17, weight: .bold))
                        .foregroundStyle(AuthDesign.deepGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white)
                        .clipShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plainTap)

                Button {
                    authRoute = .login
                } label: {
                    Text("Log in")
                        .font(authFont(17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.clear)
                        .clipShape(Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
                        )
                }
                .buttonStyle(.plainTap)

                HStack(spacing: 12) {
                    Rectangle()
                        .fill(Color.white.opacity(0.4))
                        .frame(height: 1)
                    Text("or continue with")
                        .font(authFont(13, weight: .semibold))
                        .foregroundStyle(.white)
                        .fixedSize()
                    Rectangle()
                        .fill(Color.white.opacity(0.4))
                        .frame(height: 1)
                }
                .padding(.top, 10)

                HStack(spacing: 16) {
                    landingSocialCircle(systemImage: "apple.logo") {
                        handleLandingAppleSignIn()
                    }
                    .disabled(socialAuthBusy)
                    .accessibilityLabel("Continue with Apple")

                    landingSocialCircle(assetName: "GoogleGLogo") {
                        Task {
                            socialAuthBusy = true
                            defer { socialAuthBusy = false }
                            await authViewModel.signInWithGoogle()
                            if let error = authViewModel.authService.errorMessage {
                                landingError = error
                            }
                        }
                    }
                    .disabled(socialAuthBusy)
                    .accessibilityLabel("Continue with Google")
                }
                .padding(.top, 2)

                Text("By continuing you agree to our Terms & Privacy Policy.")
                    .font(authFont(12, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
                    .onTapGesture {
                        LegalLink.open(Constants.Legal.termsOfService)
                    }
            }
            .padding(.bottom, 34)
        }
        .padding(.horizontal, 24)
    }

    private func landingSocialCircle(
        systemImage: String? = nil,
        assetName: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                SwiftUI.Circle()
                    .fill(Color.white)
                    .frame(width: 56, height: 56)
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.black)
                } else if let assetName {
                    Image(assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                }
            }
        }
        .buttonStyle(.plainTap)
    }

    private func handleLandingAppleSignIn() {
        appleSignInCoordinator.session.performSignIn { result in
            Task { @MainActor in
                socialAuthBusy = true
                defer { socialAuthBusy = false }
                switch result {
                case .success(let payload):
                    await authViewModel.signInWithApple(
                        idToken: payload.idToken,
                        rawNonce: payload.nonce,
                        fullName: payload.fullName
                    )
                    if let error = authViewModel.authService.errorMessage {
                        landingError = error
                    }
                case .failure(let error):
                    let nsError = error as NSError
                    if nsError.domain == ASAuthorizationError.errorDomain,
                       nsError.code == ASAuthorizationError.canceled.rawValue {
                        return
                    }
                    landingError = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Soft brand décor (SVG mark washed in corners)

private enum AuthDecorStyle {
    case onGreen
    case onWhite
}

private struct AuthBrandDecor: View {
    let style: AuthDecorStyle

    var body: some View {
        GeometryReader { geo in
            let fill: Color = {
                switch style {
                case .onGreen: return Color.white
                case .onWhite: return AuthDesign.brandGreen
                }
            }()
            let topOpacity: Double = style == .onGreen ? 0.14 : 0.10
            let bottomOpacity: Double = style == .onGreen ? 0.10 : 0.07

            ZStack {
                Image("HelpdeskMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(fill.opacity(topOpacity))
                    .frame(width: geo.size.width * 1.35, height: geo.size.width * 1.35)
                    .offset(x: geo.size.width * 0.28, y: -geo.size.height * 0.22)

                Image("HelpdeskMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(fill.opacity(bottomOpacity))
                    .frame(width: geo.size.width * 1.35, height: geo.size.width * 1.35)
                    .offset(x: -geo.size.width * 0.55, y: geo.size.height * 0.58)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Font helper for exact HTML sizes (avoid overloading Font.manrope)

private func authFont(_ size: CGFloat, weight: Font.Weight) -> Font {
    let relative: Font.TextStyle
    switch size {
    case ...12: relative = .caption2
    case ...13: relative = .caption
    case ...14: relative = .footnote
    case ...15: relative = .subheadline
    case ...17: relative = .body
    case ...22: relative = .title3
    case ...30: relative = .title2
    default: relative = .largeTitle
    }
    return AppFonts.manropeFixed(size: size, relativeTo: relative, weight: weight)
}

// MARK: - Login helpers

private final class LoginAppleSignInCoordinator: ObservableObject {
    let session = EcoAppleSignInSession()
}

private struct AuthFilledField<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(AuthDesign.fieldBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(AuthDesign.fieldBorder, lineWidth: 1)
            )
    }
}

// MARK: - Auth form (login + create account)

struct AuthFormSheet: View {
    let isLoginMode: Bool
    var onDismiss: (() -> Void)? = nil
    var onSwitchToSignUp: (() -> Void)? = nil
    var onSwitchToLogin: (() -> Void)? = nil
    @EnvironmentObject var authViewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var fullName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var agreedToTerms = false
    @State private var showSignUpPassword = false
    @State private var showLoginPassword = false
    @State private var socialAuthBusy = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showPasswordRecovery = false
    @State private var recoveryLogin = ""
    @State private var recoveryMessage: String?
    @StateObject private var appleSignInCoordinator = LoginAppleSignInCoordinator()

    private func closeAuthForm() {
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }

    var body: some View {
        Group {
            if isLoginMode {
                signInView
            } else {
                signUpView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                Theme.background
                AuthBrandDecor(style: .onWhite)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showPasswordRecovery) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text("We’ll email you a link to reset your password.")
                        .font(authFont(15, weight: .medium))
                        .foregroundStyle(AuthDesign.muted)
                    TextField("Username or email", text: $recoveryLogin)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let recoveryMessage {
                        Text(recoveryMessage)
                            .font(authFont(13, weight: .medium))
                            .foregroundStyle(recoveryMessage.contains("inbox") ? AuthDesign.buttonGreen : .red)
                    }
                    Button("Send reset link") {
                        Task {
                            let target = recoveryLogin.isEmpty ? email : recoveryLogin
                            if let err = await authViewModel.sendPasswordReset(login: target) {
                                recoveryMessage = err
                            } else {
                                recoveryMessage = "Check your inbox for a reset link."
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AuthDesign.buttonGreen)
                    Spacer()
                }
                .padding()
                .manropeNavigationTitle("Reset password")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { showPasswordRecovery = false }
                    }
                }
            }
        }
    }

    // MARK: Login

    private var signInView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                authBackButton
                    .padding(.top, 4)

                Image("HelpdeskMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AuthDesign.brandGreen)
                    .frame(width: 40, height: 40)
                    .padding(.top, 28)
                    .padding(.bottom, 12)

                Text("Welcome back")
                    .font(authFont(30, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(AuthDesign.ink)

                Text("Log in to keep helping your community.")
                    .font(authFont(15, weight: .medium))
                    .foregroundStyle(AuthDesign.muted)
                    .padding(.top, 6)

                labeledField("Email address") {
                    AuthFilledField {
                        TextField("you@example.com", text: $email)
                            .textFieldStyle(.plain)
                            .font(authFont(16, weight: .medium))
                            .foregroundStyle(AuthDesign.ink)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .padding(.top, 26)

                labeledField("Password") {
                    AuthFilledField {
                        HStack(spacing: 0) {
                            Group {
                                if showLoginPassword {
                                    TextField("Your password", text: $password)
                                } else {
                                    SecureField("Your password", text: $password)
                                }
                            }
                            .textFieldStyle(.plain)
                            .font(authFont(16, weight: .medium))
                            .foregroundStyle(AuthDesign.ink)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                            Button {
                                showLoginPassword.toggle()
                            } label: {
                                Image(systemName: showLoginPassword ? "eye.slash" : "eye")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(AuthDesign.eyeGray)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plainTap)
                        }
                    }
                }
                .padding(.top, 14)

                HStack {
                    Spacer()
                    Button("Forgot password?") {
                        recoveryLogin = email
                        recoveryMessage = nil
                        showPasswordRecovery = true
                    }
                    .font(authFont(14, weight: .semibold))
                    .foregroundStyle(AuthDesign.linkGreen)
                    .buttonStyle(.plainTap)
                }
                .padding(.top, 12)

                primaryAuthButton(title: "Log in", enabled: isFormValid) {
                    guard isFormValid else {
                        errorMessage = "Enter your email and password."
                        return
                    }
                    handleAuth()
                }
                .padding(.top, 20)

                if let error = errorMessage {
                    Text(error)
                        .font(authFont(13, weight: .medium))
                        .foregroundStyle(.red)
                        .padding(.top, 10)
                }

                socialSection
                    .padding(.top, 22)

                HStack(spacing: 4) {
                    Spacer()
                    Text("New to Helpdesk?")
                        .font(authFont(14, weight: .medium))
                        .foregroundStyle(AuthDesign.muted)
                    Button("Create account") {
                        onSwitchToSignUp?()
                    }
                    .font(authFont(14, weight: .bold))
                    .foregroundStyle(AuthDesign.linkGreen)
                    .buttonStyle(.plainTap)
                    Spacer()
                }
                .padding(.top, 28)
                .padding(.bottom, 30)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Sign up

    private var signUpView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                authBackButton
                    .padding(.top, 4)

                Image("HelpdeskMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AuthDesign.brandGreen)
                    .frame(width: 40, height: 40)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                Text("Create an account")
                    .font(authFont(30, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(AuthDesign.ink)

                Text("Join your community and start helping.")
                    .font(authFont(15, weight: .medium))
                    .foregroundStyle(AuthDesign.muted)
                    .padding(.top, 6)

                labeledField("Full name") {
                    AuthFilledField {
                        TextField("Jane Doe", text: $fullName)
                            .textFieldStyle(.plain)
                            .font(authFont(16, weight: .medium))
                            .foregroundStyle(AuthDesign.ink)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                    }
                }
                .padding(.top, 20)

                labeledField("Email address") {
                    AuthFilledField {
                        TextField("you@example.com", text: $email)
                            .textFieldStyle(.plain)
                            .font(authFont(16, weight: .medium))
                            .foregroundStyle(AuthDesign.ink)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .padding(.top, 14)

                labeledField("Password") {
                    AuthFilledField {
                        HStack(spacing: 0) {
                            Group {
                                if showSignUpPassword {
                                    TextField("At least 8 characters", text: $password)
                                } else {
                                    SecureField("At least 8 characters", text: $password)
                                }
                            }
                            .textFieldStyle(.plain)
                            .font(authFont(16, weight: .medium))
                            .foregroundStyle(AuthDesign.ink)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                            Button {
                                showSignUpPassword.toggle()
                            } label: {
                                Image(systemName: showSignUpPassword ? "eye.slash" : "eye")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(AuthDesign.eyeGray)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plainTap)
                        }
                    }
                }
                .padding(.top, 14)

                termsRow
                    .padding(.top, 14)

                primaryAuthButton(title: "Create account", enabled: signUpFormValid) {
                    handleAuth()
                }
                .padding(.top, 20)

                if let error = errorMessage {
                    Text(error)
                        .font(authFont(13, weight: .medium))
                        .foregroundStyle(.red)
                        .padding(.top, 10)
                }

                socialSection
                    .padding(.top, 18)

                HStack(spacing: 4) {
                    Spacer()
                    Text("Already have an account?")
                        .font(authFont(14, weight: .medium))
                        .foregroundStyle(AuthDesign.muted)
                    Button("Log in") {
                        onSwitchToLogin?()
                    }
                    .font(authFont(14, weight: .bold))
                    .foregroundStyle(AuthDesign.linkGreen)
                    .buttonStyle(.plainTap)
                    Spacer()
                }
                .padding(.top, 28)
                .padding(.bottom, 30)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Shared pieces

    private var authBackButton: some View {
        Button { closeAuthForm() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AuthDesign.ink)
                .frame(width: 44, height: 44)
                .background(AuthDesign.backChip)
                .clipShape(SwiftUI.Circle())
                .contentShape(SwiftUI.Circle())
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel("Back")
    }

    private func labeledField<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(authFont(13, weight: .semibold))
                .foregroundStyle(AuthDesign.label)
            content()
        }
    }

    private func primaryAuthButton(
        title: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView().tint(.white)
                }
                Text(title)
                    .font(authFont(17, weight: .bold))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundStyle(.white)
            .background(enabled ? AuthDesign.buttonGreen : AuthDesign.buttonGreen.opacity(0.45))
            .clipShape(Capsule(style: .continuous))
            .contentShape(Capsule())
        }
        .buttonStyle(.plainTap)
        .disabled(isLoading || (!isLoginMode && !enabled))
    }

    private var termsRow: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                agreedToTerms.toggle()
            } label: {
                Image(systemName: agreedToTerms ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(agreedToTerms ? AuthDesign.buttonGreen : AuthDesign.fieldBorder)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plainTap)
            .accessibilityLabel("Agree to terms")

            HStack(spacing: 0) {
                Text("I agree to the ")
                    .foregroundStyle(AuthDesign.label)
                Button("Terms & Conditions") {
                    LegalLink.open(Constants.Legal.termsOfService)
                }
                .foregroundStyle(AuthDesign.linkGreen)
                .fontWeight(.semibold)
                Text(" and ")
                    .foregroundStyle(AuthDesign.label)
                Button("Privacy Policy") {
                    LegalLink.open(Constants.Legal.privacyPolicy)
                }
                .foregroundStyle(AuthDesign.linkGreen)
                .fontWeight(.semibold)
                Text(".")
                    .foregroundStyle(AuthDesign.label)
            }
            .font(authFont(13, weight: .medium))
            .buttonStyle(.plainTap)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var socialSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Rectangle()
                    .fill(AuthDesign.divider)
                    .frame(height: 1)
                Text("or continue with")
                    .font(authFont(13, weight: .semibold))
                    .foregroundStyle(AuthDesign.eyeGray)
                    .fixedSize()
                Rectangle()
                    .fill(AuthDesign.divider)
                    .frame(height: 1)
            }

            HStack(spacing: 12) {
                socialPill(title: "Apple", systemImage: "apple.logo") {
                    handleAppleSignIn()
                }
                socialPill(title: "Google", assetName: "GoogleGLogo") {
                    Task {
                        socialAuthBusy = true
                        defer { socialAuthBusy = false }
                        await authViewModel.signInWithGoogle()
                    }
                }
            }
        }
    }

    private func socialPill(
        title: String,
        systemImage: String? = nil,
        assetName: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                } else if let assetName {
                    Image(assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                }
                Text(title)
                    .font(authFont(15, weight: .semibold))
                    .foregroundStyle(AuthDesign.ink)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Theme.surface)
            .clipShape(Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(AuthDesign.fieldBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plainTap)
        .disabled(socialAuthBusy)
    }

    private func handleAppleSignIn() {
        appleSignInCoordinator.session.performSignIn { result in
            Task { @MainActor in
                socialAuthBusy = true
                defer { socialAuthBusy = false }
                errorMessage = nil
                switch result {
                case .success(let payload):
                    await authViewModel.signInWithApple(
                        idToken: payload.idToken,
                        rawNonce: payload.nonce,
                        fullName: payload.fullName
                    )
                    if let error = authViewModel.authService.errorMessage {
                        errorMessage = error
                    }
                case .failure(let error):
                    let nsError = error as NSError
                    if nsError.domain == ASAuthorizationError.errorDomain,
                       nsError.code == ASAuthorizationError.canceled.rawValue {
                        return
                    }
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private var signUpFormValid: Bool {
        agreedToTerms
            && !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && email.contains("@")
            && email.count > 3
            && password.count >= 8
    }

    private var isFormValid: Bool {
        if isLoginMode {
            return !email.isEmpty && !password.isEmpty
        }
        return signUpFormValid
    }

    private func handleAuth() {
        errorMessage = nil
        isLoading = true
        Task {
            if isLoginMode {
                await authViewModel.signIn(login: email, password: password)
                if let error = authViewModel.authService.errorMessage {
                    errorMessage = error
                }
            } else {
                let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                await authViewModel.signUp(
                    email: email,
                    password: password,
                    name: trimmedName,
                    dateOfBirth: nil
                )
                if let error = authViewModel.authService.errorMessage {
                    errorMessage = error
                }
            }
            isLoading = false
        }
    }
}
