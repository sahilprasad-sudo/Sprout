import SwiftUI

struct CookingCommentsSheet: View {
    @Bindable var store: SproutStore
    let post: CookingPost
    @Environment(\.dismiss) private var dismiss

    @State private var commentText: String = ""
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        postSummaryHeader

                        Divider()

                        if post.sortedComments.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "bubble.left.and.bubble.right")
                                    .font(.title2)
                                    .foregroundStyle(Color(hex: "#10B981").opacity(0.75))
                                Text("No comments yet")
                                    .font(.subheadline.weight(.semibold))
                                Text("Be the first to share your thoughts on \(post.title).")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 36)
                        } else {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(post.sortedComments) { comment in
                                    commentRow(comment)
                                }
                            }
                        }
                    }
                    .padding(18)
                }

                commentInputBar
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Comments (\(post.comments.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var postSummaryHeader: some View {
        HStack(spacing: 12) {
            Text(post.placeholderEmoji)
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(Color(hex: post.accentHex).opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(post.title)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                Text("Posted by \(post.authorName) • \(post.createdAt.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func commentRow(_ comment: CookingComment) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(initials(for: comment.authorName))
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(hex: "#065F46"))
                .frame(width: 32, height: 32)
                .background(Color(hex: "#10B981").opacity(0.18), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(comment.authorName)
                        .font(.caption.weight(.bold))
                    Text(comment.createdAt.formatted(.relative(presentation: .named)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(comment.text)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var commentInputBar: some View {
        HStack(spacing: 10) {
            TextField("Add a comment...", text: $commentText, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...4)
                .focused($isInputFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            Button(action: submitComment) {
                Image(systemName: "paperplane.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(
                        commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? Color.gray.opacity(0.35)
                            : Color(hex: "#10B981"),
                        in: Circle()
                    )
            }
            .disabled(commentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func submitComment() {
        let trimmed = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addComment(to: post, text: trimmed)
        commentText = ""
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return letters.isEmpty ? "Y" : String(letters).uppercased()
    }
}
