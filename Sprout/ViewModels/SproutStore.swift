import Foundation
import Observation
import SwiftData
import SwiftUI
import FirebaseAuth

@Observable
final class SproutStore {
    var selectedProvider: LLMProvider = EnvLoader.googleAPIKey != nil ? .gemini : .openAI
    var isInitialLoading: Bool = true
    var isGeneratingAI: Bool = false
    var isRefreshingPicks: Bool = false
    var errorMessage: String?

    var lists: [PantryList] = []
    var activeListID: UUID?
    var messages: [StoredChatMessage] = []
    var cookingPosts: [CookingPost] = []
    var isSyncingCookingFeed: Bool = false
    var cookingFeedError: String?

    // MARK: - User Account & Preferences

    var isSignedIn: Bool = UserDefaults.standard.bool(forKey: "sprout_isSignedIn") {
        didSet { UserDefaults.standard.set(isSignedIn, forKey: "sprout_isSignedIn") }
    }
    var hasSkippedAuth: Bool = UserDefaults.standard.bool(forKey: "sprout_hasSkippedAuth") {
        didSet { UserDefaults.standard.set(hasSkippedAuth, forKey: "sprout_hasSkippedAuth") }
    }
    var shouldShowAuthScreen: Bool {
        !isSignedIn && !hasSkippedAuth
    }
    var userName: String = UserDefaults.standard.string(forKey: "sprout_userName") ?? "" {
        didSet { UserDefaults.standard.set(userName, forKey: "sprout_userName") }
    }
    var userEmail: String = UserDefaults.standard.string(forKey: "sprout_userEmail") ?? "" {
        didSet { UserDefaults.standard.set(userEmail, forKey: "sprout_userEmail") }
    }
    var authMethod: String = UserDefaults.standard.string(forKey: "sprout_authMethod") ?? "Firebase Email" {
        didSet { UserDefaults.standard.set(authMethod, forKey: "sprout_authMethod") }
    }
    var householdSize: Int = {
        let saved = UserDefaults.standard.integer(forKey: "sprout_householdSize")
        return saved > 0 ? saved : 2
    }() {
        didSet {
            UserDefaults.standard.set(householdSize, forKey: "sprout_householdSize")
            syncProfileToCloudIfNeeded()
        }
    }
    var dietaryPreference: DietaryPreference = DietaryPreference(
        rawValue: UserDefaults.standard.string(forKey: "sprout_dietaryPreference") ?? ""
    ) ?? .all {
        didSet {
            UserDefaults.standard.set(dietaryPreference.rawValue, forKey: "sprout_dietaryPreference")
            syncProfileToCloudIfNeeded()
        }
    }

    var firebaseUID: String?
    var isAuthLoading: Bool = false
    var isSyncingCloud: Bool = false
    var authErrorMessage: String?
    var lastSyncedAt: Date?

    var aiPicks: [SuggestedItemDTO] = [
        SuggestedItemDTO(name: "Basmati Rice", subtitle: "Steamed rice & pulao", unitNote: "2 kg", emoji: "🍚", category: "Grains & Dal", accentHex: "#F59E0B"),
        SuggestedItemDTO(name: "Thick Poha", subtitle: "Quick kanda poha", unitNote: "500 g", emoji: "🥣", category: "Pantry", accentHex: "#10B981"),
        SuggestedItemDTO(name: "Adrak & Dhaniya", subtitle: "Chai & fresh garnish", unitNote: "1 bunch", emoji: "🌿", category: "Veggies", accentHex: "#14B8A6"),
        SuggestedItemDTO(name: "Roasted Makhana", subtitle: "Light evening snack", unitNote: "100 g", emoji: "🍿", category: "Snacks", accentHex: "#6366F1")
    ]

    let trendingPrompts: [TrendingPrompt] = [
        TrendingPrompt(icon: "flame.fill", title: "High-protein veg", prompt: "Suggest high-protein vegetarian Indian staples for my weekly list"),
        TrendingPrompt(icon: "sunrise.fill", title: "Tiffin & nashta", prompt: "What should I add for quick Indian breakfast and tiffin ideas?"),
        TrendingPrompt(icon: "leaf.fill", title: "Sabzi & dal restock", prompt: "Help me restock everyday dal, sabzi, and tadka essentials"),
        TrendingPrompt(icon: "cup.and.saucer.fill", title: "Chai & snacks", prompt: "Suggest healthy evening chai-time snacks to add to my list"),
        TrendingPrompt(icon: "fork.knife", title: "Paneer Butter Masala", prompt: "I want to cook Paneer Butter Masala and Jeera Rice tonight. What ingredients should I add?")
    ]

    let listTemplates: [ListTemplate] = [
        ListTemplate(
            name: "Weekly Ration",
            icon: "basket.fill",
            accentHex: "#10B981",
            items: [
                SuggestedItemDTO(name: "Chakki Fresh Atta", subtitle: "Everyday rotis", unitNote: "5 kg", emoji: "🌾", category: "Grains & Dal", accentHex: "#F59E0B"),
                SuggestedItemDTO(name: "Toor Dal", subtitle: "Everyday dal tadka", unitNote: "1 kg", emoji: "🫘", category: "Grains & Dal", accentHex: "#F97316"),
                SuggestedItemDTO(name: "Amul Taaza Milk", subtitle: "Morning chai & curd", unitNote: "1 L", emoji: "🥛", category: "Dairy", accentHex: "#3B82F6"),
                SuggestedItemDTO(name: "Fresh Paneer", subtitle: "Protein-rich sabzi", unitNote: "200 g", emoji: "🧀", category: "Dairy", accentHex: "#10B981")
            ]
        ),
        ListTemplate(
            name: "Sabzi Mandi",
            icon: "leaf.fill",
            accentHex: "#14B8A6",
            items: [
                SuggestedItemDTO(name: "Pyaz (Onions)", subtitle: "Sabzi & tadka base", unitNote: "2 kg", emoji: "🧅", category: "Veggies", accentHex: "#EC4899"),
                SuggestedItemDTO(name: "Desi Tamatar", subtitle: "Gravy & salad", unitNote: "1 kg", emoji: "🍅", category: "Veggies", accentHex: "#EF4444"),
                SuggestedItemDTO(name: "Aloo (Potatoes)", subtitle: "Paratha & dry sabzi", unitNote: "2 kg", emoji: "🥔", category: "Veggies", accentHex: "#F59E0B"),
                SuggestedItemDTO(name: "Bhindi & Palak", subtitle: "Fresh green veggies", unitNote: "500 g", emoji: "🥬", category: "Veggies", accentHex: "#10B981")
            ]
        ),
        ListTemplate(
            name: "Tiffin Prep",
            icon: "takeoutbag.and.cup.and.straw.fill",
            accentHex: "#F59E0B",
            items: [
                SuggestedItemDTO(name: "Thick Poha", subtitle: "10-min morning nashta", unitNote: "500 g", emoji: "🥣", category: "Pantry", accentHex: "#F59E0B"),
                SuggestedItemDTO(name: "Idli / Dosa Batter", subtitle: "Quick crispy breakfast", unitNote: "1 kg", emoji: "🥞", category: "Dairy", accentHex: "#10B981"),
                SuggestedItemDTO(name: "Besan (Gram Flour)", subtitle: "Cheela & pakora", unitNote: "500 g", emoji: "🌾", category: "Grains & Dal", accentHex: "#F97316"),
                SuggestedItemDTO(name: "Fresh Curd (Dahi)", subtitle: "Raita & parathas", unitNote: "400 g", emoji: "🥛", category: "Dairy", accentHex: "#3B82F6")
            ]
        ),
        ListTemplate(
            name: "Festival & Pooja",
            icon: "sparkles",
            accentHex: "#EC4899",
            items: [
                SuggestedItemDTO(name: "Desi Cow Ghee", subtitle: "Diya & prasad", unitNote: "500 ml", emoji: "🧈", category: "Dairy", accentHex: "#F59E0B"),
                SuggestedItemDTO(name: "Kaju & Badam", subtitle: "Kheer & mithai", unitNote: "250 g", emoji: "🥜", category: "Snacks", accentHex: "#F97316"),
                SuggestedItemDTO(name: "Elaichi (Cardamom)", subtitle: "Aromatic sweets", unitNote: "50 g", emoji: "🌿", category: "Spices & Chai", accentHex: "#10B981"),
                SuggestedItemDTO(name: "Fresh Coconut", subtitle: "Pooja & chutney", unitNote: "2 pcs", emoji: "🥥", category: "Veggies", accentHex: "#14B8A6")
            ]
        )
    ]

    private var modelContext: ModelContext?
    private let aiChain = SproutAIChain()
    private let firebase = FirebaseService()

    var activeList: PantryList? {
        lists.first(where: { $0.id == activeListID }) ?? lists.first
    }

    /// Non-staple items on the active list (To Buy + Checked Off)
    var activeListItems: [GroceryItem] {
        guard let list = activeList else { return [] }
        return list.items
            .filter { !$0.isPantryStaple }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Pantry staples tracked at home across the active list
    var pantryStaples: [GroceryItem] {
        guard let list = activeList else { return [] }
        return list.items
            .filter { $0.isPantryStaple }
            .sorted { $0.name < $1.name }
    }

    var pendingItems: [GroceryItem] {
        activeListItems.filter { !$0.isChecked }
    }

    var checkedItems: [GroceryItem] {
        activeListItems.filter { $0.isChecked }
    }

    var pendingCount: Int { pendingItems.count }
    var checkedCount: Int { checkedItems.count }

    var completionProgress: Double {
        let total = activeListItems.count
        guard total > 0 else { return 0 }
        return Double(checkedCount) / Double(total)
    }

    // MARK: - SwiftData Setup & Seeding

    func configure(with context: ModelContext) {
        guard modelContext == nil else { return }
        modelContext = context
        loadData()
    }

    func loadData() {
        guard let context = modelContext else { return }
        let listDescriptor = FetchDescriptor<PantryList>(sortBy: [SortDescriptor(\.createdAt)])
        let fetchedLists = (try? context.fetch(listDescriptor)) ?? []

        if fetchedLists.isEmpty {
            seedInitialData(in: context)
        } else {
            lists = fetchedLists
            if activeListID == nil {
                activeListID = lists.first?.id
            }
        }

        let msgDescriptor = FetchDescriptor<StoredChatMessage>(sortBy: [SortDescriptor(\.timestamp)])
        messages = (try? context.fetch(msgDescriptor)) ?? []

        loadCookingPosts(in: context)

        if let user = firebase.currentUser {
            firebaseUID = user.uid
            isSignedIn = true
            if let displayName = user.displayName, !displayName.isEmpty {
                userName = displayName
            }
            if let email = user.email, !email.isEmpty {
                userEmail = email
            }
            authMethod = "Firebase Email"
            Task { await syncWithCloud() }
        }
    }

    private func seedInitialData(in context: ModelContext) {
        let weekly = PantryList(name: "Weekly Ration", icon: "basket.fill", accentHex: "#10B981")
        context.insert(weekly)

        let starterItems = [
            GroceryItem(name: "Chakki Fresh Atta", subtitle: "Everyday rotis", unitNote: "5 kg", emoji: "🌾", category: "Grains & Dal", accentHex: "#F59E0B", list: weekly),
            GroceryItem(name: "Amul Taaza Milk", subtitle: "Morning chai & curd", unitNote: "1 L", emoji: "🥛", category: "Dairy", accentHex: "#3B82F6", list: weekly),
            GroceryItem(name: "Fresh Paneer", subtitle: "Protein-rich sabzi", unitNote: "200 g", emoji: "🧀", category: "Dairy", accentHex: "#10B981", list: weekly),
            GroceryItem(name: "Toor Dal", subtitle: "Everyday dal tadka", unitNote: "1 kg", emoji: "🫘", category: "Grains & Dal", accentHex: "#F97316", isChecked: true, list: weekly),
            // Pantry staples at home
            GroceryItem(name: "Desi Ghee", subtitle: "In kitchen shelf", unitNote: "500 ml", emoji: "🧈", category: "Dairy", accentHex: "#F59E0B", isPantryStaple: true, isRunningLow: false, list: weekly),
            GroceryItem(name: "Haldi & Mirch", subtitle: "Spice box", unitNote: "200 g", emoji: "🌶️", category: "Spices & Chai", accentHex: "#EF4444", isPantryStaple: true, isRunningLow: false, list: weekly),
            GroceryItem(name: "Chai Patti", subtitle: "Morning masala chai", unitNote: "250 g", emoji: "🫖", category: "Spices & Chai", accentHex: "#10B981", isPantryStaple: true, isRunningLow: false, list: weekly),
            GroceryItem(name: "Mustard Oil", subtitle: "Tadka & cooking", unitNote: "1 L", emoji: "🫙", category: "Pantry", accentHex: "#F59E0B", isPantryStaple: true, isRunningLow: false, list: weekly)
        ]

        for item in starterItems {
            context.insert(item)
        }

        let sabzi = PantryList(name: "Sabzi Mandi", icon: "leaf.fill", accentHex: "#14B8A6")
        context.insert(sabzi)
        for dto in listTemplates[1].items {
            let item = GroceryItem(
                name: dto.name,
                subtitle: dto.subtitle,
                unitNote: dto.unitNote,
                emoji: dto.emoji,
                category: dto.category,
                accentHex: dto.accentHex,
                list: sabzi
            )
            context.insert(item)
        }

        saveContext()
        lists = [weekly, sabzi]
        activeListID = weekly.id
    }

    func finishInitialShimmer() async {
        try? await Task.sleep(for: .milliseconds(800))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            isInitialLoading = false
        }
    }

    // MARK: - List Management

    func selectList(_ list: PantryList) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            activeListID = list.id
        }
    }

    func createList(name: String, template: ListTemplate? = nil) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let context = modelContext else { return }

        let newList = PantryList(
            name: trimmed,
            icon: template?.icon ?? "checklist",
            accentHex: template?.accentHex ?? "#10B981"
        )
        context.insert(newList)

        if let template {
            for dto in template.items {
                let item = GroceryItem(
                    name: dto.name,
                    subtitle: dto.subtitle,
                    unitNote: dto.unitNote,
                    emoji: dto.emoji,
                    category: dto.category,
                    accentHex: dto.accentHex,
                    list: newList
                )
                context.insert(item)
            }
        }

        saveContext()
        if let uid = firebaseUID {
            Task {
                do {
                    try await firebase.upsertList(uid: uid, list: newList)
                    for item in newList.items {
                        try await firebase.upsertItem(uid: uid, listID: newList.id, item: item)
                    }
                } catch {
                    authErrorMessage = "Firestore sync error: \(error.localizedDescription)"
                }
            }
        }

        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            lists.append(newList)
            activeListID = newList.id
        }
    }

    // MARK: - Item Actions

    func isInActiveList(_ item: SuggestedItemDTO) -> Bool {
        activeListItems.contains { $0.name.lowercased() == item.name.lowercased() }
    }

    func toggleSuggestedItem(_ dto: SuggestedItemDTO) {
        guard let list = activeList else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            if let existing = activeListItems.first(where: { $0.name.lowercased() == dto.name.lowercased() }) {
                deleteItem(existing)
            } else {
                let newItem = GroceryItem(
                    name: dto.name,
                    subtitle: dto.subtitle,
                    unitNote: dto.unitNote,
                    emoji: dto.emoji,
                    category: dto.category,
                    accentHex: dto.accentHex,
                    list: list
                )
                insertItem(newItem)
            }
        }
    }

    func addAllSuggested(_ items: [SuggestedItemDTO]) {
        guard let list = activeList else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            for dto in items where !isInActiveList(dto) {
                let newItem = GroceryItem(
                    name: dto.name,
                    subtitle: dto.subtitle,
                    unitNote: dto.unitNote,
                    emoji: dto.emoji,
                    category: dto.category,
                    accentHex: dto.accentHex,
                    list: list
                )
                insertItem(newItem)
            }
        }
    }

    func addCustomItem(name: String, unitNote: String, category: String = "Pantry", isStaple: Bool = false) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let list = activeList else { return }

        let note = unitNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let emoji = Self.emoji(for: trimmed, category: category)

        let newItem = GroceryItem(
            name: trimmed,
            subtitle: isStaple ? "At home" : category,
            unitNote: note.isEmpty ? "1 pack" : note,
            emoji: emoji,
            category: category,
            accentHex: "#10B981",
            isPantryStaple: isStaple,
            list: list
        )

        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            insertItem(newItem)
        }
    }

    func toggleChecked(_ item: GroceryItem) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
            item.isChecked.toggle()
            saveContext()
        }
        syncItemToCloudIfNeeded(item)
    }

    func toggleRunningLow(_ staple: GroceryItem) {
        guard let list = activeList else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            staple.isRunningLow.toggle()
            if staple.isRunningLow {
                let alreadyOnBuyList = activeListItems.contains { $0.name.lowercased() == staple.name.lowercased() }
                if !alreadyOnBuyList {
                    let buyItem = GroceryItem(
                        name: staple.name,
                        subtitle: "Restock (running low)",
                        unitNote: staple.unitNote,
                        emoji: staple.emoji,
                        category: staple.category,
                        accentHex: staple.accentHex,
                        list: list
                    )
                    insertItem(buyItem)
                }
            }
            saveContext()
        }
        syncItemToCloudIfNeeded(staple)
    }

    func updateQuantity(for item: GroceryItem, delta: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            let newQty = item.quantity + delta
            if newQty <= 0 {
                deleteItem(item)
            } else {
                item.quantity = newQty
                saveContext()
                syncItemToCloudIfNeeded(item)
            }
        }
    }

    func removeItem(_ item: GroceryItem) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
            deleteItem(item)
        }
    }

    func clearCheckedItems() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
            for item in checkedItems {
                deleteItem(item)
            }
        }
    }

    // MARK: - WhatsApp / Family Share Formatter

    func formattedShareText() -> String {
        let listName = activeList?.name ?? "Sprout List"
        guard !pendingItems.isEmpty else {
            return "🌿 *\(listName)*\nAll items are checked off!"
        }

        let grouped = Dictionary(grouping: pendingItems, by: { $0.category })
        var lines: [String] = ["🌿 *\(listName) — To Buy*", ""]

        for category in grouped.keys.sorted() {
            lines.append("*\(category)*")
            for item in grouped[category] ?? [] {
                let qtyPrefix = item.quantity > 1 ? "\(item.quantity)x " : ""
                lines.append("• \(item.emoji) \(qtyPrefix)\(item.name) (\(item.unitNote))")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Account & Data Management (Firebase Auth + Firestore)

    func signUpWithEmail(name: String, email: String, password: String) async -> Bool {
        isAuthLoading = true
        authErrorMessage = nil
        defer { isAuthLoading = false }

        do {
            let user = try await firebase.signUp(name: name, email: email, password: password)
            firebaseUID = user.uid
            userName = user.name
            userEmail = user.email
            authMethod = "Firebase Email"
            isSignedIn = true

            try await firebase.saveUserProfile(
                uid: user.uid,
                name: user.name,
                email: user.email,
                householdSize: householdSize,
                dietaryPreference: dietaryPreference.rawValue
            )
            try await firebase.syncAllListsToCloud(uid: user.uid, lists: lists)
            lastSyncedAt = Date()
            return true
        } catch {
            authErrorMessage = error.localizedDescription
            return false
        }
    }

    func signInWithEmail(email: String, password: String) async -> Bool {
        isAuthLoading = true
        authErrorMessage = nil
        defer { isAuthLoading = false }

        do {
            let user = try await firebase.signIn(email: email, password: password)
            firebaseUID = user.uid
            userName = user.name
            userEmail = user.email
            authMethod = "Firebase Email"
            isSignedIn = true

            await syncWithCloud()
            return true
        } catch {
            authErrorMessage = error.localizedDescription
            return false
        }
    }

    func sendPasswordReset(email: String) async -> Bool {
        isAuthLoading = true
        authErrorMessage = nil
        defer { isAuthLoading = false }

        do {
            try await firebase.sendPasswordReset(email: email)
            return true
        } catch {
            authErrorMessage = error.localizedDescription
            return false
        }
    }

    func updateProfile(name: String, email: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty { userName = cleanName }
        userEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if let uid = firebaseUID {
            Task {
                do {
                    try? await firebase.updateDisplayName(userName)
                    try await firebase.saveUserProfile(
                        uid: uid,
                        name: userName,
                        email: userEmail,
                        householdSize: householdSize,
                        dietaryPreference: dietaryPreference.rawValue
                    )
                } catch {
                    authErrorMessage = "Firestore profile error: \(error.localizedDescription)"
                }
            }
        }
    }

    func skipAuth() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            hasSkippedAuth = true
            authErrorMessage = nil
        }
    }

    func signOut() {
        try? firebase.signOut()
        firebaseUID = nil
        isSignedIn = false
        hasSkippedAuth = false
        userName = ""
        userEmail = ""
        authMethod = "Firebase Email"
        lastSyncedAt = nil
        authErrorMessage = nil
    }

    func syncWithCloud() async {
        guard let uid = firebaseUID, !isSyncingCloud else { return }
        isSyncingCloud = true
        defer { isSyncingCloud = false }

        do {
            let cloud = try await firebase.fetchCloudData(uid: uid)
            if let profile = cloud.profile {
                if let name = profile.name, !name.isEmpty { userName = name }
                if let size = profile.householdSize, size > 0 { householdSize = size }
                if let dietRaw = profile.dietaryPreference, let pref = DietaryPreference(rawValue: dietRaw) {
                    dietaryPreference = pref
                }
            }

            if cloud.lists.isEmpty {
                try await firebase.saveUserProfile(
                    uid: uid,
                    name: userName,
                    email: userEmail,
                    householdSize: householdSize,
                    dietaryPreference: dietaryPreference.rawValue
                )
                try await firebase.syncAllListsToCloud(uid: uid, lists: lists)
            } else if let context = modelContext {
                applyCloudLists(cloud.lists, in: context)
            }
            authErrorMessage = nil
            lastSyncedAt = Date()
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    private func applyCloudLists(_ cloudLists: [CloudListPayload], in context: ModelContext) {
        for existing in lists {
            context.delete(existing)
        }
        var restored: [PantryList] = []
        for cList in cloudLists {
            let pList = PantryList(
                id: cList.id,
                name: cList.name,
                icon: cList.icon,
                accentHex: cList.accentHex,
                createdAt: cList.createdAt
            )
            context.insert(pList)
            for cItem in cList.items {
                let gItem = GroceryItem(
                    id: cItem.id,
                    name: cItem.name,
                    subtitle: cItem.subtitle,
                    unitNote: cItem.unitNote,
                    emoji: cItem.emoji,
                    category: cItem.category,
                    accentHex: cItem.accentHex,
                    quantity: cItem.quantity,
                    isChecked: cItem.isChecked,
                    isPantryStaple: cItem.isPantryStaple,
                    isRunningLow: cItem.isRunningLow,
                    createdAt: cItem.createdAt,
                    list: pList
                )
                context.insert(gItem)
            }
            restored.append(pList)
        }
        saveContext()
        lists = restored
        if activeListID == nil || !lists.contains(where: { $0.id == activeListID }) {
            activeListID = lists.first?.id
        }
    }

    func restoreStarterLists() {
        guard let context = modelContext, lists.isEmpty else { return }
        seedInitialData(in: context)
        if let uid = firebaseUID {
            Task { try? await firebase.syncAllListsToCloud(uid: uid, lists: lists) }
        }
    }

    func deleteAllData() async {
        if let uid = firebaseUID {
            try? await firebase.deleteAccountAndCloudData(uid: uid)
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            if let context = modelContext {
                for list in lists {
                    context.delete(list)
                }
                for msg in messages {
                    context.delete(msg)
                }
                saveContext()
            }
            lists.removeAll()
            messages.removeAll()
            cookingPosts.removeAll()
            activeListID = nil
            errorMessage = nil
            signOut()
            householdSize = 2
            dietaryPreference = .all
        }
    }

    // MARK: - Cooking Feed

    private var cookingActorID: String {
        if let uid = firebaseUID, !uid.isEmpty {
            return uid
        }
        let key = "sprout_device_actor_id"
        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let generated = UUID().uuidString
        UserDefaults.standard.set(generated, forKey: key)
        return generated
    }

    private func loadCookingPosts(in context: ModelContext) {
        let descriptor = FetchDescriptor<CookingPost>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        let fetched = (try? context.fetch(descriptor)) ?? []
        if fetched.isEmpty {
            seedCookingPosts(in: context)
        } else {
            cookingPosts = fetched
        }
        Task { await fetchCookingFeed() }
    }

    private func seedCookingPosts(in context: ModelContext) {
        let now = Date()
        let post1 = CookingPost(
            authorName: "Ananya Sharma",
            title: "Paneer Butter Masala & Garlic Naan",
            caption: "Slow-simmered tomato-cashew gravy with a generous dollop of white butter and roasted kasuri methi. Weekend dinner sorted!",
            tag: "Dinner",
            cookingTime: "35 mins",
            placeholderEmoji: "🍛",
            accentHex: "#F97316",
            likeCount: 18,
            isLiked: false,
            shareCount: 4,
            createdAt: now.addingTimeInterval(-3600 * 3)
        )
        let comment1 = CookingComment(
            authorName: "Rohan",
            text: "Kasuri methi at the end makes all the difference!",
            createdAt: now.addingTimeInterval(-3600 * 2),
            post: post1
        )
        let comment2 = CookingComment(
            authorName: "Meera",
            text: "Looks delicious! Did you use fresh paneer?",
            createdAt: now.addingTimeInterval(-3600 * 1),
            post: post1
        )

        let post2 = CookingPost(
            authorName: "Kabir Verma",
            title: "Crispy Kanda Poha with Sev",
            caption: "Morning tiffin prep in 12 minutes — mustard seeds, curry leaves, roasted peanuts, and a squeeze of fresh nimbu.",
            tag: "Breakfast",
            cookingTime: "12 mins",
            placeholderEmoji: "🥣",
            accentHex: "#F59E0B",
            likeCount: 11,
            isLiked: true,
            shareCount: 2,
            createdAt: now.addingTimeInterval(-3600 * 10)
        )

        let post3 = CookingPost(
            authorName: "Priya Nair",
            title: "Adrak Elaichi Masala Chai",
            caption: "Crushed fresh ginger and green cardamom boiled with Assam CTC and full-cream milk. Perfect rainy evening cup.",
            tag: "Snacks",
            cookingTime: "10 mins",
            placeholderEmoji: "🫖",
            accentHex: "#10B981",
            likeCount: 24,
            isLiked: false,
            shareCount: 6,
            createdAt: now.addingTimeInterval(-3600 * 24)
        )

        context.insert(post1)
        context.insert(comment1)
        context.insert(comment2)
        context.insert(post2)
        context.insert(post3)
        saveContext()
        cookingPosts = [post1, post2, post3]
    }

    func fetchCookingFeed() async {
        guard !isSyncingCookingFeed, let context = modelContext else { return }
        isSyncingCookingFeed = true
        cookingFeedError = nil
        defer { isSyncingCookingFeed = false }

        do {
            let cloudPosts = try await firebase.fetchCookingPosts()
            guard !cloudPosts.isEmpty else { return }

            let actorID = cookingActorID
            let existingByID = Dictionary(uniqueKeysWithValues: cookingPosts.map { ($0.id, $0) })

            var updatedPosts: [CookingPost] = []
            var cloudIDs = Set<UUID>()

            for cPost in cloudPosts {
                cloudIDs.insert(cPost.id)
                let likedByMe = cPost.likedBy.contains(actorID)

                if let existing = existingByID[cPost.id] {
                    existing.authorId = cPost.authorId
                    existing.authorName = cPost.authorName
                    existing.title = cPost.title
                    existing.caption = cPost.caption
                    existing.tag = cPost.tag
                    existing.cookingTime = cPost.cookingTime
                    existing.photoURL = cPost.photoURL
                    existing.placeholderEmoji = cPost.placeholderEmoji
                    existing.accentHex = cPost.accentHex
                    existing.likeCount = cPost.likeCount
                    existing.isLiked = likedByMe
                    existing.shareCount = cPost.shareCount

                    let existingCommentIDs = Set(existing.comments.map(\.id))
                    for cComment in cPost.comments where !existingCommentIDs.contains(cComment.id) {
                        let newComment = CookingComment(
                            id: cComment.id,
                            authorName: cComment.authorName,
                            text: cComment.text,
                            createdAt: cComment.createdAt,
                            post: existing
                        )
                        context.insert(newComment)
                        existing.comments.append(newComment)
                    }
                    updatedPosts.append(existing)
                } else {
                    let newPost = CookingPost(
                        id: cPost.id,
                        authorId: cPost.authorId,
                        authorName: cPost.authorName,
                        title: cPost.title,
                        caption: cPost.caption,
                        tag: cPost.tag,
                        cookingTime: cPost.cookingTime,
                        photoURL: cPost.photoURL,
                        placeholderEmoji: cPost.placeholderEmoji,
                        accentHex: cPost.accentHex,
                        likeCount: cPost.likeCount,
                        isLiked: likedByMe,
                        shareCount: cPost.shareCount,
                        createdAt: cPost.createdAt
                    )
                    context.insert(newPost)
                    for cComment in cPost.comments {
                        let comment = CookingComment(
                            id: cComment.id,
                            authorName: cComment.authorName,
                            text: cComment.text,
                            createdAt: cComment.createdAt,
                            post: newPost
                        )
                        context.insert(comment)
                        newPost.comments.append(comment)
                    }
                    updatedPosts.append(newPost)
                }
            }

            for existing in cookingPosts where !cloudIDs.contains(existing.id) && existing.authorId.isEmpty {
                context.delete(existing)
            }

            let unsyncedLocal = cookingPosts.filter { !cloudIDs.contains($0.id) && !$0.authorId.isEmpty }
            let combined = (unsyncedLocal + updatedPosts).sorted { $0.createdAt > $1.createdAt }
            saveContext()

            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                cookingPosts = combined
            }
        } catch {
            cookingFeedError = error.localizedDescription
        }
    }

    func createCookingPost(
        title: String,
        caption: String,
        tag: String,
        cookingTime: String,
        photoData: Data?
    ) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, let context = modelContext else { return }

        let author = userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "You" : userName
        let categoryEmoji = CookingCategory(rawValue: tag)?.emoji ?? "🍲"
        let actorID = cookingActorID

        let post = CookingPost(
            authorId: actorID,
            authorName: author,
            title: cleanTitle,
            caption: cleanCaption,
            tag: tag,
            cookingTime: cookingTime.trimmingCharacters(in: .whitespacesAndNewlines),
            photoData: photoData,
            placeholderEmoji: categoryEmoji,
            accentHex: "#10B981",
            createdAt: Date()
        )
        context.insert(post)
        saveContext()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            cookingPosts.insert(post, at: 0)
        }

        Task {
            do {
                var uploadedURL: String?
                if let photoData {
                    uploadedURL = try await firebase.uploadCookingPhoto(postID: post.id, data: photoData)
                    post.photoURL = uploadedURL
                    saveContext()
                }
                try await firebase.upsertCookingPost(
                    postID: post.id,
                    authorId: actorID,
                    authorName: post.authorName,
                    title: post.title,
                    caption: post.caption,
                    tag: post.tag,
                    cookingTime: post.cookingTime,
                    photoURL: uploadedURL,
                    placeholderEmoji: post.placeholderEmoji,
                    accentHex: post.accentHex,
                    likeCount: post.likeCount,
                    likedBy: [],
                    shareCount: post.shareCount,
                    createdAt: post.createdAt
                )
                cookingFeedError = nil
            } catch {
                cookingFeedError = "Cloud upload failed: \(error.localizedDescription)"
            }
        }
    }

    func toggleLike(for post: CookingPost) {
        let newLikedState = !post.isLiked
        withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) {
            post.isLiked = newLikedState
            post.likeCount = max(0, post.likeCount + (newLikedState ? 1 : -1))
            saveContext()
        }

        let actorID = cookingActorID
        let postID = post.id
        Task {
            try? await firebase.toggleCookingPostLike(postID: postID, likerID: actorID, isLiked: newLikedState)
        }
    }

    func addComment(to post: CookingPost, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let context = modelContext else { return }

        let author = userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "You" : userName
        let comment = CookingComment(
            authorName: author,
            text: trimmed,
            createdAt: Date(),
            post: post
        )
        context.insert(comment)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            post.comments.append(comment)
            saveContext()
        }

        let postID = post.id
        let commentID = comment.id
        let createdAt = comment.createdAt
        Task {
            try? await firebase.addCookingComment(
                postID: postID,
                commentID: commentID,
                authorName: author,
                text: trimmed,
                createdAt: createdAt
            )
        }
    }

    func recordShare(for post: CookingPost) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            post.shareCount += 1
            saveContext()
        }

        let postID = post.id
        Task {
            try? await firebase.incrementCookingPostShare(postID: postID)
        }
    }

    func deleteCookingPost(_ post: CookingPost) {
        let postID = post.id
        let hasPhoto = post.photoData != nil || post.photoURL != nil
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            modelContext?.delete(post)
            cookingPosts.removeAll { $0.id == postID }
            saveContext()
        }

        Task {
            try? await firebase.deleteCookingPost(postID: postID, hasPhoto: hasPhoto)
        }
    }

    private func syncProfileToCloudIfNeeded() {
        guard let uid = firebaseUID else { return }
        Task {
            do {
                try await firebase.saveUserProfile(
                    uid: uid,
                    name: userName,
                    email: userEmail,
                    householdSize: householdSize,
                    dietaryPreference: dietaryPreference.rawValue
                )
            } catch {
                authErrorMessage = "Firestore profile error: \(error.localizedDescription)"
            }
        }
    }

    private func syncItemToCloudIfNeeded(_ item: GroceryItem) {
        guard let uid = firebaseUID, let listID = item.list?.id else { return }
        Task {
            do {
                try await firebase.upsertItem(uid: uid, listID: listID, item: item)
            } catch {
                authErrorMessage = "Firestore item error: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - AI Calls

    func resetChat() {
        withAnimation(.easeInOut(duration: 0.25)) {
            if let context = modelContext {
                for msg in messages {
                    context.delete(msg)
                }
                saveContext()
            }
            messages.removeAll()
            errorMessage = nil
        }
    }

    func refreshAIPicks() async {
        guard !isRefreshingPicks else { return }
        isRefreshingPicks = true
        errorMessage = nil
        defer { isRefreshingPicks = false }

        do {
            let currentDTOs = activeListItems.map {
                SuggestedItemDTO(name: $0.name, subtitle: $0.subtitle, unitNote: $0.unitNote, emoji: $0.emoji, category: $0.category, accentHex: $0.accentHex)
            }
            let stockDTOs = pantryStaples.filter { !$0.isRunningLow }.map {
                SuggestedItemDTO(name: $0.name, subtitle: $0.subtitle, unitNote: $0.unitNote, emoji: $0.emoji, category: $0.category, accentHex: $0.accentHex)
            }
            let result = try await aiChain.run(
                query: "Suggest 4 Indian kitchen & pantry items that pair well with my current list.",
                currentList: currentDTOs,
                pantryStock: stockDTOs,
                provider: selectedProvider,
                householdSize: householdSize,
                dietaryPreference: dietaryPreference
            )
            if !result.items.isEmpty {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) {
                    aiPicks = result.items
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sendPrompt(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isGeneratingAI else { return }

        errorMessage = nil
        let userMsg = StoredChatMessage(isUser: true, text: trimmed)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
            appendChatMessage(userMsg)
            isGeneratingAI = true
        }

        do {
            let currentDTOs = activeListItems.map {
                SuggestedItemDTO(name: $0.name, subtitle: $0.subtitle, unitNote: $0.unitNote, emoji: $0.emoji, category: $0.category, accentHex: $0.accentHex)
            }
            let stockDTOs = (checkedItems + pantryStaples.filter { !$0.isRunningLow }).map {
                SuggestedItemDTO(name: $0.name, subtitle: $0.subtitle, unitNote: $0.unitNote, emoji: $0.emoji, category: $0.category, accentHex: $0.accentHex)
            }
            let result = try await aiChain.run(
                query: trimmed,
                currentList: currentDTOs,
                pantryStock: stockDTOs,
                provider: selectedProvider,
                householdSize: householdSize,
                dietaryPreference: dietaryPreference
            )
            let aiMsg = StoredChatMessage(
                isUser: false,
                text: result.message,
                suggestedItems: result.items,
                providerUsed: selectedProvider.modelDisplayName
            )
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                appendChatMessage(aiMsg)
                isGeneratingAI = false
            }
        } catch {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                isGeneratingAI = false
                errorMessage = error.localizedDescription
                appendChatMessage(
                    StoredChatMessage(
                        isUser: false,
                        text: "I ran into an issue reaching \(selectedProvider.rawValue): \(error.localizedDescription)",
                        providerUsed: selectedProvider.modelDisplayName
                    )
                )
            }
        }
    }

    func scanParchiImage(_ imageData: Data) async {
        guard !isGeneratingAI else { return }
        errorMessage = nil

        let userMsg = StoredChatMessage(isUser: true, text: "📸 Scanned a kirana parchi / fridge photo")
        withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
            appendChatMessage(userMsg)
            isGeneratingAI = true
        }

        do {
            let currentDTOs = activeListItems.map {
                SuggestedItemDTO(name: $0.name, subtitle: $0.subtitle, unitNote: $0.unitNote, emoji: $0.emoji, category: $0.category, accentHex: $0.accentHex)
            }
            let result = try await aiChain.runVisionScan(imageData: imageData, currentList: currentDTOs)
            let aiMsg = StoredChatMessage(
                isUser: false,
                text: result.message,
                suggestedItems: result.items,
                providerUsed: "Gemini 4 Hydrogen Vision"
            )
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                appendChatMessage(aiMsg)
                isGeneratingAI = false
            }
        } catch {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                isGeneratingAI = false
                errorMessage = error.localizedDescription
                appendChatMessage(
                    StoredChatMessage(
                        isUser: false,
                        text: "Could not scan the photo: \(error.localizedDescription)",
                        providerUsed: "Gemini 4 Hydrogen Vision"
                    )
                )
            }
        }
    }

    // MARK: - Persistence Helpers

    private func insertItem(_ item: GroceryItem) {
        modelContext?.insert(item)
        saveContext()
        syncItemToCloudIfNeeded(item)
    }

    private func deleteItem(_ item: GroceryItem) {
        let itemID = item.id
        let listID = item.list?.id
        modelContext?.delete(item)
        saveContext()
        if let uid = firebaseUID, let listID {
            Task {
                do {
                    try await firebase.deleteItem(uid: uid, listID: listID, itemID: itemID)
                } catch {
                    authErrorMessage = "Firestore delete error: \(error.localizedDescription)"
                }
            }
        }
    }

    private func appendChatMessage(_ msg: StoredChatMessage) {
        modelContext?.insert(msg)
        messages.append(msg)
        saveContext()
    }

    private func saveContext() {
        try? modelContext?.save()
    }

    private static func emoji(for name: String, category: String) -> String {
        let lower = name.lowercased()
        if lower.contains("milk") || lower.contains("dahi") || lower.contains("curd") { return "🥛" }
        if lower.contains("paneer") || lower.contains("cheese") { return "🧀" }
        if lower.contains("ghee") || lower.contains("butter") { return "🧈" }
        if lower.contains("rice") || lower.contains("chawal") { return "🍚" }
        if lower.contains("atta") || lower.contains("wheat") || lower.contains("besan") { return "🌾" }
        if lower.contains("dal") || lower.contains("rajma") || lower.contains("chana") { return "🫘" }
        if lower.contains("chai") || lower.contains("tea") || lower.contains("coffee") { return "🫖" }
        if lower.contains("onion") || lower.contains("pyaz") { return "🧅" }
        if lower.contains("tomato") || lower.contains("tamatar") { return "🍅" }
        if lower.contains("potato") || lower.contains("aloo") { return "🥔" }
        if lower.contains("egg") || lower.contains("anda") { return "🥚" }
        switch category {
        case "Dairy": return "🥛"
        case "Veggies": return "🥬"
        case "Spices & Chai": return "🫖"
        case "Snacks": return "🍿"
        default: return "🧺"
        }
    }
}
