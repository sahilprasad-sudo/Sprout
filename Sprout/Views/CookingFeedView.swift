import SwiftData
import SwiftUI
import UIKit

struct CookingFeedView: View {
    @Bindable var store: SproutStore
    var onOpenCreatePost: () -> Void = {}
    var onOpenSettings: () -> Void = {}

    @State private var selectedCategory: CookingCategory = .all
    @State private var activeCommentPost: CookingPost?
    @State private var showCreateSheet: Bool = false

    private var filteredPosts: [CookingPost] {
        if selectedCategory == .all {
            return store.cookingPosts
        }
        return store.cookingPosts.filter { $0.tag == selectedCategory.rawValue }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerRow
                categoryFilterStrip
                createPostPromptCard

                if let feedError = store.cookingFeedError {
                    Text(feedError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                if filteredPosts.isEmpty {
                    emptyStateCard
                } else {
                    LazyVStack(spacing: 16) {
                        ForEach(filteredPosts) { post in
                            CookingPostCard(
                                post: post,
                                onLike: { store.toggleLike(for: post) },
                                onComment: { activeCommentPost = post },
                                onShare: { store.recordShare(for: post) },
                                onDelete: { store.deleteCookingPost(post) }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 110)
        }
        .refreshable {
            await store.fetchCookingFeed()
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .sheet(isPresented: $showCreateSheet) {
            CreateCookingPostView(store: store)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $activeCommentPost) { post in
            CookingCommentsSheet(store: store, post: post)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "flame.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color(hex: "#10B981"))

                VStack(alignment: .leading, spacing: 1) {
                    Text("Kitchen Stories")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Share what you cooked today")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                showCreateSheet = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                    Text("Post Dish")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Color(hex: "#10B981"), in: Capsule())
                .shadow(color: Color(hex: "#10B981").opacity(0.28), radius: 6, y: 3)
            }
            .buttonStyle(.plain)

            Button(action: onOpenSettings) {
                Image(systemName: store.isSignedIn ? "person.crop.circle.fill" : "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(store.isSignedIn ? Color(hex: "#10B981") : .primary)
                    .frame(width: 38, height: 38)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Category Filter

    private var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CookingCategory.allCases) { category in
                    let isSelected = selectedCategory == category
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            selectedCategory = category
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(category.emoji)
                                .font(.caption)
                            Text(category.rawValue)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? Color(hex: "#10B981") : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .shadow(color: .black.opacity(isSelected ? 0.1 : 0.04), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Quick Create Prompt

    private var createPostPromptCard: some View {
        Button {
            showCreateSheet = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "camera.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(hex: "#10B981"))
                    .frame(width: 40, height: 40)
                    .background(Color(hex: "#10B981").opacity(0.14), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Cooked something tasty?")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Post a photo & recipe note for the community")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Empty State

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            Text(selectedCategory.emoji)
                .font(.system(size: 40))
            Text("No \(selectedCategory.rawValue.lowercased()) posts yet")
                .font(.subheadline.weight(.bold))
            Text("Be the first to share a photo from your kitchen!")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Share a Dish") {
                showCreateSheet = true
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(Color(hex: "#10B981"), in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Cooking Post Card

private struct CookingPostCard: View {
    let post: CookingPost
    let onLike: () -> Void
    let onComment: () -> Void
    let onShare: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Author Header
            HStack(spacing: 10) {
                Text(initials(for: post.authorName))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(hex: "#065F46"))
                    .frame(width: 38, height: 38)
                    .background(Color(hex: "#10B981").opacity(0.18), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(post.authorName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(post.createdAt.formatted(.relative(presentation: .named)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(post.tag)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(hex: "#059669"))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#10B981").opacity(0.14), in: Capsule())

                Menu {
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete Post", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
            }

            // Photo or Styled Dish Banner
            if let data = post.photoData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else if let urlString = post.photoURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    case .failure:
                        dishPlaceholderBanner
                    default:
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(hex: post.accentHex).opacity(0.14))
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                            .overlay(ProgressView().tint(Color(hex: "#10B981")))
                    }
                }
            } else {
                dishPlaceholderBanner
            }

            // Title & Caption
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: 8) {
                    Text(post.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)

                    if (post.photoData != nil || post.photoURL != nil) && !post.cookingTime.isEmpty {
                        Label(post.cookingTime, systemImage: "clock")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                if !post.caption.isEmpty {
                    Text(post.caption)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            // Action Bar: Like, Comment, Share
            HStack(spacing: 20) {
                Button(action: onLike) {
                    HStack(spacing: 5) {
                        Image(systemName: post.isLiked ? "heart.fill" : "heart")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(post.isLiked ? .red : .secondary)
                            .symbolEffect(.bounce, value: post.isLiked)
                        Text("\(post.likeCount)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(post.isLiked ? .red : .secondary)
                            .contentTransition(.numericText())
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                Button(action: onComment) {
                    HStack(spacing: 5) {
                        Image(systemName: "bubble.right")
                            .font(.subheadline.weight(.semibold))
                        Text("\(post.comments.count)")
                            .font(.caption.weight(.semibold))
                            .contentTransition(.numericText())
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)

                Spacer()

                shareButton
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }

    @ViewBuilder
    private var shareButton: some View {
        if let data = post.photoData, let uiImage = UIImage(data: data) {
            ShareLink(
                item: Image(uiImage: uiImage),
                preview: SharePreview(post.title, image: Image(uiImage: uiImage))
            ) {
                shareLabel
            }
            .simultaneousGesture(TapGesture().onEnded { onShare() })
        } else {
            ShareLink(item: post.shareText) {
                shareLabel
            }
            .simultaneousGesture(TapGesture().onEnded { onShare() })
        }
    }

    private var shareLabel: some View {
        HStack(spacing: 5) {
            Image(systemName: "square.and.arrow.up")
                .font(.subheadline.weight(.semibold))
            Text(post.shareCount > 0 ? "Share (\(post.shareCount))" : "Share")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(Color(hex: "#059669"))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: "#10B981").opacity(0.14), in: Capsule())
    }

    private var dishPlaceholderBanner: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: post.accentHex).opacity(0.22), Color(hex: "#10B981").opacity(0.12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 6) {
                Text(post.placeholderEmoji)
                    .font(.system(size: 52))
                if !post.cookingTime.isEmpty {
                    Label(post.cookingTime, systemImage: "clock")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return letters.isEmpty ? "Y" : String(letters).uppercased()
    }
}
