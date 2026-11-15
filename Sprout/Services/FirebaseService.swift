import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import Foundation

struct CloudItemPayload: Sendable {
    let id: UUID
    let name: String
    let subtitle: String
    let unitNote: String
    let emoji: String
    let category: String
    let accentHex: String
    let quantity: Int
    let isChecked: Bool
    let isPantryStaple: Bool
    let isRunningLow: Bool
    let createdAt: Date
}

struct CloudListPayload: Sendable {
    let id: UUID
    let name: String
    let icon: String
    let accentHex: String
    let createdAt: Date
    let items: [CloudItemPayload]
}

struct CloudProfilePayload: Sendable {
    let name: String?
    let email: String?
    let householdSize: Int?
    let dietaryPreference: String?
}

struct CloudCookingCommentPayload: Sendable {
    let id: UUID
    let authorName: String
    let text: String
    let createdAt: Date
}

struct CloudCookingPostPayload: Sendable {
    let id: UUID
    let authorId: String
    let authorName: String
    let title: String
    let caption: String
    let tag: String
    let cookingTime: String
    let photoURL: String?
    let placeholderEmoji: String
    let accentHex: String
    let likeCount: Int
    let likedBy: [String]
    let shareCount: Int
    let createdAt: Date
    let comments: [CloudCookingCommentPayload]
}

final class FirebaseService {
    private var auth: Auth { Auth.auth() }
    private var db: Firestore { Firestore.firestore() }
    private var storage: Storage { Storage.storage() }

    var currentUser: User? {
        auth.currentUser
    }

    // MARK: - Email & Password Authentication

    func signUp(name: String, email: String, password: String) async throws -> (uid: String, name: String, email: String) {
        let result = try await auth.createUser(withEmail: email, password: password)
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = cleanName.isEmpty ? "Sprout User" : cleanName

        let changeRequest = result.user.createProfileChangeRequest()
        changeRequest.displayName = resolvedName
        try await changeRequest.commitChanges()

        return (result.user.uid, resolvedName, result.user.email ?? email)
    }

    func signIn(email: String, password: String) async throws -> (uid: String, name: String, email: String) {
        let result = try await auth.signIn(withEmail: email, password: password)
        let resolvedName = result.user.displayName ?? "Sprout User"
        return (result.user.uid, resolvedName, result.user.email ?? email)
    }

    func sendPasswordReset(email: String) async throws {
        try await auth.sendPasswordReset(withEmail: email)
    }

    func updateDisplayName(_ name: String) async throws {
        guard let user = auth.currentUser else { return }
        let changeRequest = user.createProfileChangeRequest()
        changeRequest.displayName = name
        try await changeRequest.commitChanges()
    }

    func signOut() throws {
        try auth.signOut()
    }

    // MARK: - Firestore User Profile

    func saveUserProfile(
        uid: String,
        name: String,
        email: String,
        householdSize: Int,
        dietaryPreference: String
    ) async throws {
        let data: [String: Any] = [
            "name": name,
            "email": email,
            "householdSize": householdSize,
            "dietaryPreference": dietaryPreference,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        try await db.collection("users").document(uid).setData(data, merge: true)
    }

    // MARK: - Firestore Lists & Items Sync

    func upsertList(uid: String, list: PantryList) async throws {
        let listRef = db.collection("users").document(uid)
            .collection("lists").document(list.id.uuidString)

        let data: [String: Any] = [
            "id": list.id.uuidString,
            "name": list.name,
            "icon": list.icon,
            "accentHex": list.accentHex,
            "createdAt": Timestamp(date: list.createdAt)
        ]
        try await listRef.setData(data, merge: true)
    }

    func upsertItem(uid: String, listID: UUID, item: GroceryItem) async throws {
        let itemRef = db.collection("users").document(uid)
            .collection("lists").document(listID.uuidString)
            .collection("items").document(item.id.uuidString)

        let data: [String: Any] = [
            "id": item.id.uuidString,
            "name": item.name,
            "subtitle": item.subtitle,
            "unitNote": item.unitNote,
            "emoji": item.emoji,
            "category": item.category,
            "accentHex": item.accentHex,
            "quantity": item.quantity,
            "isChecked": item.isChecked,
            "isPantryStaple": item.isPantryStaple,
            "isRunningLow": item.isRunningLow,
            "createdAt": Timestamp(date: item.createdAt)
        ]
        try await itemRef.setData(data, merge: true)
    }

    func deleteItem(uid: String, listID: UUID, itemID: UUID) async throws {
        let itemRef = db.collection("users").document(uid)
            .collection("lists").document(listID.uuidString)
            .collection("items").document(itemID.uuidString)
        try await itemRef.delete()
    }

    func syncAllListsToCloud(uid: String, lists: [PantryList]) async throws {
        for list in lists {
            try await upsertList(uid: uid, list: list)
            for item in list.items {
                try await upsertItem(uid: uid, listID: list.id, item: item)
            }
        }
    }

    func fetchCloudData(uid: String) async throws -> (profile: CloudProfilePayload?, lists: [CloudListPayload]) {
        let userDoc = try await db.collection("users").document(uid).getDocument()
        var profile: CloudProfilePayload?
        if let data = userDoc.data() {
            profile = CloudProfilePayload(
                name: data["name"] as? String,
                email: data["email"] as? String,
                householdSize: data["householdSize"] as? Int,
                dietaryPreference: data["dietaryPreference"] as? String
            )
        }

        let listsSnapshot = try await db.collection("users").document(uid)
            .collection("lists")
            .order(by: "createdAt")
            .getDocuments()

        var loadedLists: [CloudListPayload] = []
        for listDoc in listsSnapshot.documents {
            let lData = listDoc.data()
            guard let listID = UUID(uuidString: lData["id"] as? String ?? listDoc.documentID) else { continue }

            let itemsSnapshot = try await listDoc.reference.collection("items").getDocuments()
            var loadedItems: [CloudItemPayload] = []
            for itemDoc in itemsSnapshot.documents {
                let iData = itemDoc.data()
                guard let itemID = UUID(uuidString: iData["id"] as? String ?? itemDoc.documentID) else { continue }
                let item = CloudItemPayload(
                    id: itemID,
                    name: iData["name"] as? String ?? "Item",
                    subtitle: iData["subtitle"] as? String ?? "",
                    unitNote: iData["unitNote"] as? String ?? "1 pack",
                    emoji: iData["emoji"] as? String ?? "🧺",
                    category: iData["category"] as? String ?? "Pantry",
                    accentHex: iData["accentHex"] as? String ?? "#10B981",
                    quantity: iData["quantity"] as? Int ?? 1,
                    isChecked: iData["isChecked"] as? Bool ?? false,
                    isPantryStaple: iData["isPantryStaple"] as? Bool ?? false,
                    isRunningLow: iData["isRunningLow"] as? Bool ?? false,
                    createdAt: (iData["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                )
                loadedItems.append(item)
            }

            let listPayload = CloudListPayload(
                id: listID,
                name: lData["name"] as? String ?? "Kitchen List",
                icon: lData["icon"] as? String ?? "basket.fill",
                accentHex: lData["accentHex"] as? String ?? "#10B981",
                createdAt: (lData["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
                items: loadedItems
            )
            loadedLists.append(listPayload)
        }

        return (profile, loadedLists)
    }

    // MARK: - Delete Account & Firestore Data

    func deleteAccountAndCloudData(uid: String) async throws {
        let userRef = db.collection("users").document(uid)
        let listsSnapshot = try await userRef.collection("lists").getDocuments()

        for listDoc in listsSnapshot.documents {
            let itemsSnapshot = try await listDoc.reference.collection("items").getDocuments()
            for itemDoc in itemsSnapshot.documents {
                try? await itemDoc.reference.delete()
            }
            try? await listDoc.reference.delete()
        }

        try? await userRef.delete()

        if let user = auth.currentUser {
            try await user.delete()
        }
    }

    // MARK: - Cooking Feed (Firebase Storage + Firestore)

    func uploadCookingPhoto(postID: UUID, data: Data) async throws -> String {
        let ref = storage.reference().child("cooking_posts/\(postID.uuidString).jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: metadata)
        let url = try await ref.downloadURL()
        return url.absoluteString
    }

    func upsertCookingPost(
        postID: UUID,
        authorId: String,
        authorName: String,
        title: String,
        caption: String,
        tag: String,
        cookingTime: String,
        photoURL: String?,
        placeholderEmoji: String,
        accentHex: String,
        likeCount: Int,
        likedBy: [String],
        shareCount: Int,
        createdAt: Date
    ) async throws {
        var data: [String: Any] = [
            "id": postID.uuidString,
            "authorId": authorId,
            "authorName": authorName,
            "title": title,
            "caption": caption,
            "tag": tag,
            "cookingTime": cookingTime,
            "placeholderEmoji": placeholderEmoji,
            "accentHex": accentHex,
            "likeCount": likeCount,
            "likedBy": likedBy,
            "shareCount": shareCount,
            "createdAt": Timestamp(date: createdAt)
        ]
        if let photoURL {
            data["photoURL"] = photoURL
        }
        try await db.collection("cooking_posts").document(postID.uuidString).setData(data, merge: true)
    }

    func fetchCookingPosts() async throws -> [CloudCookingPostPayload] {
        let snapshot = try await db.collection("cooking_posts")
            .order(by: "createdAt", descending: true)
            .getDocuments()

        var posts: [CloudCookingPostPayload] = []
        for doc in snapshot.documents {
            let d = doc.data()
            guard let postID = UUID(uuidString: d["id"] as? String ?? doc.documentID) else { continue }

            let commentsSnapshot = try await doc.reference.collection("comments")
                .order(by: "createdAt")
                .getDocuments()

            var comments: [CloudCookingCommentPayload] = []
            for cDoc in commentsSnapshot.documents {
                let cData = cDoc.data()
                guard let commentID = UUID(uuidString: cData["id"] as? String ?? cDoc.documentID) else { continue }
                comments.append(
                    CloudCookingCommentPayload(
                        id: commentID,
                        authorName: cData["authorName"] as? String ?? "Sprout User",
                        text: cData["text"] as? String ?? "",
                        createdAt: (cData["createdAt"] as? Timestamp)?.dateValue() ?? Date()
                    )
                )
            }

            posts.append(
                CloudCookingPostPayload(
                    id: postID,
                    authorId: d["authorId"] as? String ?? "",
                    authorName: d["authorName"] as? String ?? "Sprout User",
                    title: d["title"] as? String ?? "Homemade Dish",
                    caption: d["caption"] as? String ?? "",
                    tag: d["tag"] as? String ?? "Dinner",
                    cookingTime: d["cookingTime"] as? String ?? "",
                    photoURL: d["photoURL"] as? String,
                    placeholderEmoji: d["placeholderEmoji"] as? String ?? "🍲",
                    accentHex: d["accentHex"] as? String ?? "#10B981",
                    likeCount: d["likeCount"] as? Int ?? 0,
                    likedBy: d["likedBy"] as? [String] ?? [],
                    shareCount: d["shareCount"] as? Int ?? 0,
                    createdAt: (d["createdAt"] as? Timestamp)?.dateValue() ?? Date(),
                    comments: comments
                )
            )
        }
        return posts
    }

    func toggleCookingPostLike(postID: UUID, likerID: String, isLiked: Bool) async throws {
        let ref = db.collection("cooking_posts").document(postID.uuidString)
        let delta: Int64 = isLiked ? 1 : -1
        let likedByUpdate = isLiked
            ? FieldValue.arrayUnion([likerID])
            : FieldValue.arrayRemove([likerID])
        try await ref.updateData([
            "likeCount": FieldValue.increment(delta),
            "likedBy": likedByUpdate
        ])
    }

    func addCookingComment(
        postID: UUID,
        commentID: UUID,
        authorName: String,
        text: String,
        createdAt: Date
    ) async throws {
        let ref = db.collection("cooking_posts").document(postID.uuidString)
            .collection("comments").document(commentID.uuidString)
        let data: [String: Any] = [
            "id": commentID.uuidString,
            "authorName": authorName,
            "text": text,
            "createdAt": Timestamp(date: createdAt)
        ]
        try await ref.setData(data)
    }

    func incrementCookingPostShare(postID: UUID) async throws {
        let ref = db.collection("cooking_posts").document(postID.uuidString)
        try await ref.updateData([
            "shareCount": FieldValue.increment(Int64(1))
        ])
    }

    func deleteCookingPost(postID: UUID, hasPhoto: Bool) async throws {
        let postRef = db.collection("cooking_posts").document(postID.uuidString)
        let commentsSnapshot = try await postRef.collection("comments").getDocuments()
        for cDoc in commentsSnapshot.documents {
            try? await cDoc.reference.delete()
        }
        try await postRef.delete()

        if hasPhoto {
            let storageRef = storage.reference().child("cooking_posts/\(postID.uuidString).jpg")
            try? await storageRef.delete()
        }
    }
}
