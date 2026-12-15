//
//  EcoAuthChrome.swift
//  Helpdecks
//
//  Shared chrome for login / sign-up (pastel gradient, bordered fields, social rows).
//

import SwiftUI

enum EcoAuthChrome {
    static let pastelGradient = LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.88, blue: 0.90),
            Color(red: 1.0, green: 0.95, blue: 0.82),
            Theme.greenTint,
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct EcoAuthBackButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 40, height: 40)
                .background {
                    SwiftUI.Circle().fill(.ultraThinMaterial)
                }
        }
        .buttonStyle(.plainTap)
        .accessibilityLabel("Back")
    }
}

struct EcoAuthFieldRow<Content: View>: View {
    let systemImage: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color(.systemGray))
                .frame(width: 24, alignment: .center)

            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Theme.background.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(.systemGray4), lineWidth: 1)
        )
    }
}

struct EcoAuthOrDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(Color(.systemGray4))
                .frame(height: 1)
            Text("Or Log in with")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .fixedSize()
            Rectangle()
                .fill(Color(.systemGray4))
                .frame(height: 1)
        }
    }
}

struct EcoSocialPillButton: View {
    let title: String
    let systemImageName: String?
    var foreground: Color = .primary
    var background: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let name = systemImageName {
                    Image(systemName: name)
                        .font(.system(size: 18, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(foreground)
            .background(background)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
        }
        .buttonStyle(.plainTap)
    }
}

struct EcoBlackPillButton: View {
    let title: String
    var isEnabled: Bool = true
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                }
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .foregroundStyle(.white)
            .background(isEnabled ? Color.black : Color.gray.opacity(0.35))
            .clipShape(Capsule())
        }
        .buttonStyle(.plainTap)
        .disabled(!isEnabled || isLoading)
    }
}
