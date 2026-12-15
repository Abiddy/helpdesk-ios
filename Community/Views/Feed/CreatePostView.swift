//
//  CreatePostView.swift
//  Helpdecks
//

import SwiftUI

struct CreatePostView: View {
    @EnvironmentObject var feedViewModel: FeedViewModel
    @Environment(\.dismiss) private var dismiss

    var preselectedCircle: CircleCategory? = nil
    var circle: Circle? = nil  // When set (e.g. from location group), post to this circle
    @State private var selectedCategory: CircleCategory = .buySell
    @State private var title = ""
    @State private var postBody = ""
    @State private var isSubmitting = false

    var body: some View {
        NavigationStack {
            Form {
                if let circle = circle {
                    Section("Group") {
                        HStack {
                            Image(systemName: circle.iconName)
                                .foregroundColor(.blue)
                            Text(circle.name)
                                .fontWeight(.medium)
                        }
                    }
                } else {
                    Section("Circle") {
                        Picker("Category", selection: $selectedCategory) {
                            ForEach(CircleCategory.topicCases) { category in
                                Text(category.rawValue).tag(category)
                            }
                        }
                    }
                }

                Section("Post") {
                    TextField("Title", text: $title)
                    TextEditor(text: $postBody)
                        .frame(minHeight: 120)
                }
            }
            .brandedNavigationTitle("New Post")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") { Task { await submit() } }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSubmitting)
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                if let pre = preselectedCircle {
                    selectedCategory = pre
                }
            }
            .transparentNavigationBar()
        }
    }

    private func submit() async {
        isSubmitting = true
        let circleId: String
        let circleName: String
        if let circle = circle {
            circleId = circle.id
            circleName = circle.name
        } else {
            circleId = selectedCategory.circleId
            circleName = selectedCategory.rawValue
        }
        let success = await feedViewModel.createPost(
            circleId: circleId,
            circleName: circleName,
            title: title.trimmingCharacters(in: .whitespaces),
            body: postBody.trimmingCharacters(in: .whitespaces)
        )
        isSubmitting = false
        if success { dismiss() }
    }
}
