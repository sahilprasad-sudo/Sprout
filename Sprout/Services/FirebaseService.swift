import FirebaseAuth
import FirebaseFirestore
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

final class FirebaseService {
    private var auth: Auth { Auth.auth() }
    private var db: Firestore { Firestore.firestore() }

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
}
