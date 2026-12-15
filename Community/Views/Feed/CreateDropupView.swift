//
//  CreateDropupView.swift
//  Helpdecks
//
//  Dropup menu when + button is tapped: "Make a Post" or "Helpdeck Card"
//

import SwiftUI

struct CreateDropupView: View {
    @Environment(\.dismiss) private var dismiss
    let onMakePost: () -> Void
    let onHelpdeckCard: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }

            VStack(spacing: 0) {
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        onMakePost()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 20))
                            .foregroundColor(.blue)
                            .frame(width: 28, alignment: .center)
                        Text("Make a Post")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Theme.background)
                }
                .buttonStyle(.plainTap)

                Divider()
                    .padding(.leading, 56)

                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        onHelpdeckCard()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.green)
                            .frame(width: 28, alignment: .center)
                        Text("Helpdeck Card")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Theme.background)
                }
                .buttonStyle(.plainTap)
            }
            .background(Theme.surface)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color(.separator).opacity(0.5), lineWidth: 0.5)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Color.black.opacity(0.3))
        .ignoresSafeArea()
    }
}
