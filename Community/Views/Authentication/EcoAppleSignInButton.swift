//
//  EcoAppleSignInButton.swift
//  Helpdecks
//
//  Sign in with Apple → Firebase. Requires Apple + Firebase console setup.
//

import AuthenticationServices
import CryptoKit
import SwiftUI
import UIKit

func ecoRandomNonce(length: Int = 32) -> String {
    let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
    var result = ""
    result.reserveCapacity(length)
    for _ in 0..<length {
        result.append(charset.randomElement()!)
    }
    return result
}

func ecoSha256(_ input: String) -> String {
    let data = Data(input.utf8)
    let hash = SHA256.hash(data: data)
    return hash.compactMap { String(format: "%02x", $0) }.joined()
}

/// Styled like the reference “white pill” social button; forwards Apple credentials to your handler.
struct EcoAppleSignInButton: View {
    @State private var currentNonce: String?
    var onComplete: (Result<(idToken: String, nonce: String, fullName: PersonNameComponents?), Error>) -> Void

    var body: some View {
        SignInWithAppleButton(.signIn) { request in
            let nonce = ecoRandomNonce()
            currentNonce = nonce
            request.requestedScopes = [.fullName, .email]
            request.nonce = ecoSha256(nonce)
        } onCompletion: { result in
            switch result {
            case .success(let authorization):
                guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
                      let tokenData = appleIDCredential.identityToken,
                      let idToken = String(data: tokenData, encoding: .utf8),
                      let nonce = currentNonce else {
                    onComplete(.failure(EcoAppleSignInError.missingToken))
                    return
                }
                onComplete(.success((idToken, nonce, appleIDCredential.fullName)))
            case .failure(let error):
                onComplete(.failure(error))
            }
        }
        .signInWithAppleButtonStyle(.white)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color(.systemGray4), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
    }
}

enum EcoAppleSignInError: LocalizedError {
    case missingToken

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "Could not read Sign in with Apple token."
        }
    }
}

// MARK: - Icon-only Apple sign-in (avoids clipping `SignInWithAppleButton` text in a small circle)

typealias EcoAppleSignInResult = Result<(idToken: String, nonce: String, fullName: PersonNameComponents?), Error>

final class EcoAppleSignInSession: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var currentNonce: String?
    private var completion: ((EcoAppleSignInResult) -> Void)?

    func performSignIn(completion: @escaping (EcoAppleSignInResult) -> Void) {
        self.completion = completion
        let nonce = ecoRandomNonce()
        currentNonce = nonce

        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = ecoSha256(nonce)

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    @MainActor
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        if let anchor = EcoAuthPresenter.rootViewController()?.view.window {
            return anchor
        }

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first
        return window ?? UIWindow()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        defer { completion = nil }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = credential.identityToken,
              let idToken = String(data: tokenData, encoding: .utf8),
              let nonce = currentNonce else {
            completion?(.failure(EcoAppleSignInError.missingToken))
            return
        }
        completion?(.success((idToken, nonce, credential.fullName)))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        defer { completion = nil }
        completion?(.failure(error))
    }
}

/// White circle + Apple logo; runs the same Sign in with Apple flow as `EcoAppleSignInButton`.
struct EcoAppleSignInIconButton: View {
    var diameter: CGFloat = 56
    var onComplete: (EcoAppleSignInResult) -> Void

    @StateObject private var sessionHolder = EcoAppleSignInSessionHolder()

    var body: some View {
        Button {
            sessionHolder.session.performSignIn { onComplete($0) }
        } label: {
            ZStack {
                SwiftUI.Circle()
                    .fill(Color.white)
                    .frame(width: diameter, height: diameter)
                Image(systemName: "apple.logo")
                    .font(.system(size: diameter * 0.46, weight: .regular))
                    .foregroundStyle(.black)
            }
            .overlay(
                SwiftUI.Circle()
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    .frame(width: diameter, height: diameter)
            )
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel("Continue with Apple")
    }
}

private final class EcoAppleSignInSessionHolder: ObservableObject {
    let session = EcoAppleSignInSession()
}
