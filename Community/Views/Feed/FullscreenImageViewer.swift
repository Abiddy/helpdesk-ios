//
//  FullscreenImageViewer.swift
//  Helpdecks
//
//  Full-screen post image viewer with pinch-friendly fit and dismiss.
//

import SwiftUI

struct FullscreenImageViewer: View {
    let urls: [String]
    var startIndex: Int = 0
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $page) {
                ForEach(Array(urls.enumerated()), id: \.offset) { index, urlString in
                    ZoomableRemoteImage(urlString: urlString)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: urls.count > 1 ? .automatic : .never))

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.18))
                            .clipShape(SwiftUI.Circle())
                    }
                    .buttonStyle(.plainTap)
                    .accessibilityLabel("Close")
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                Spacer()
            }
        }
        .onAppear {
            page = min(max(0, startIndex), max(0, urls.count - 1))
        }
        .preferredColorScheme(.dark)
    }
}

private struct ZoomableRemoteImage: View {
    let urlString: String

    var body: some View {
        GeometryReader { geo in
            AsyncImage(url: URL(string: urlString)) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                case .failure:
                    Image(systemName: "photo")
                        .font(.system(size: 40))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: geo.size.width, height: geo.size.height)
                case .empty:
                    ProgressView()
                        .tint(.white)
                        .frame(width: geo.size.width, height: geo.size.height)
                @unknown default:
                    Color.clear
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
    }
}
