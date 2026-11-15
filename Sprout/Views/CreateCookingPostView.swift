import PhotosUI
import SwiftUI
import UIKit

struct CreateCookingPostView: View {
    @Bindable var store: SproutStore
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var caption: String = ""
    @State private var selectedCategory: CookingCategory = .dinner
    @State private var cookingTime: String = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var isLoadingPhoto: Bool = false

    private var canPost: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    photoPickerSection
                    dishDetailsSection
                    categorySection
                }
                .padding(20)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Share Your Cooking")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        store.createCookingPost(
                            title: title,
                            caption: caption,
                            tag: selectedCategory.rawValue,
                            cookingTime: cookingTime,
                            photoData: selectedPhotoData
                        )
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(canPost ? Color(hex: "#10B981") : .secondary)
                    .disabled(!canPost || isLoadingPhoto)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task { await loadPhoto(from: newItem) }
            }
        }
    }

    // MARK: - Photo Picker

    private var photoPickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let data = selectedPhotoData, let uiImage = UIImage(data: data) {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    HStack(spacing: 8) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Change", systemImage: "photo.on.rectangle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.black.opacity(0.6), in: Capsule())
                        }

                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedPhotoData = nil
                                selectedPhotoItem = nil
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(.black.opacity(0.6), in: Circle())
                        }
                    }
                    .padding(12)
                }
            } else {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    VStack(spacing: 10) {
                        if isLoadingPhoto {
                            ProgressView()
                                .tint(Color(hex: "#10B981"))
                        } else {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(Color(hex: "#10B981"))
                                .frame(width: 58, height: 58)
                                .background(Color(hex: "#10B981").opacity(0.14), in: Circle())
                        }

                        Text(isLoadingPhoto ? "Loading photo..." : "Add a photo of your dish")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        Text("Tap to choose from your Photo Library")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 170)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                            .foregroundStyle(Color(hex: "#10B981").opacity(0.45))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Dish Details

    private var dishDetailsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dish Details")
                .font(.subheadline.weight(.bold))

            VStack(spacing: 12) {
                TextField("Dish name (e.g. Aloo Paratha & Curd)", text: $title)
                    .font(.subheadline.weight(.medium))
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                TextField("Share your recipe, tips, or story...", text: $caption, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(4...8)
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                HStack(spacing: 10) {
                    Image(systemName: "clock")
                        .foregroundStyle(Color(hex: "#10B981"))
                    TextField("Cook time (optional, e.g. 25 mins)", text: $cookingTime)
                        .font(.subheadline)
                }
                .padding(14)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - Category Picker

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Meal Type")
                .font(.subheadline.weight(.bold))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CookingCategory.allCases.filter { $0 != .all }) { category in
                        let isSelected = selectedCategory == category
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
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
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Image Compression

    private func loadPhoto(from item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }

        guard let rawData = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: rawData) else {
            return
        }

        let resized = resizeImage(image, maxDimension: 1200)
        if let compressed = resized.jpegData(compressionQuality: 0.72) {
            await MainActor.run {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    selectedPhotoData = compressed
                }
            }
        }
    }

    private func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }

        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
