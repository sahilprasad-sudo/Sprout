import SwiftData
import SwiftUI

struct SettingsView: View {
    @Bindable var store: SproutStore
    @Environment(\.dismiss) private var dismiss

    @State private var authMode: AuthMode = .signIn
    @State private var authName = ""
    @State private var authEmail = ""
    @State private var authPassword = ""
    @State private var resetSentMessage: String?

    @State private var showEditProfileSheet = false
    @State private var draftName = ""

    @State private var showSignOutAlert = false
    @State private var showClearChatAlert = false
    @State private var showDeleteAllAlert = false

    enum AuthMode: String, CaseIterable, Identifiable {
        case signIn = "Sign In"
        case signUp = "Create Account"
        var id: String { rawValue }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                accountSection
                kitchenPreferencesSection
                aiAndPrivacySection
                dataManagementSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showEditProfileSheet) {
                editProfileSheet
            }
            .alert("Sign Out?", isPresented: $showSignOutAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Sign Out", role: .destructive) {
                    store.signOut()
                }
            } message: {
                Text("Your local lists will stay on this device, and cloud sync will pause until you sign back in.")
            }
            .alert("Clear AI Chat History?", isPresented: $showClearChatAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Clear Chats", role: .destructive) {
                    store.resetChat()
                }
            } message: {
                Text("This permanently deletes all saved conversations with Sprout AI.")
            }
            .alert("Delete Account?", isPresented: $showDeleteAllAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Account", role: .destructive) {
                    Task {
                        await store.deleteAllData()
                    }
                }
            } message: {
                Text("This permanently deletes your Firebase account, Firestore cloud lists, local lists, items, and AI chats. This action cannot be undone.")
            }
        }
    }

    // MARK: - Account Section

    private var accountSection: some View {
        Section {
            if store.isSignedIn {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "#10B981").opacity(0.18))
                            .frame(width: 50, height: 50)
                        Text(initials(for: store.userName))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color(hex: "#059669"))
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.userName.isEmpty ? "Sprout User" : store.userName)
                            .font(.headline)
                        if !store.userEmail.isEmpty {
                            Text(store.userEmail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button("Edit") {
                        draftName = store.userName
                        showEditProfileSheet = true
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(hex: "#10B981"))
                }
                .padding(.vertical, 4)

                Button {
                    Task { await store.syncWithCloud() }
                } label: {
                    HStack {
                        Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if store.isSyncingCloud {
                            ProgressView()
                                .controlSize(.small)
                        } else if let syncedAt = store.lastSyncedAt {
                            Text(syncedAt, style: .time)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .disabled(store.isSyncingCloud)

                if let error = store.authErrorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button(role: .destructive) {
                    showSignOutAlert = true
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Mode", selection: $authMode) {
                        ForEach(AuthMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    if authMode == .signUp {
                        TextField("Full Name", text: $authName)
                            .textContentType(.name)
                            .padding(10)
                            .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                    }

                    TextField("Email", text: $authEmail)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))

                    SecureField("Password (min 6 characters)", text: $authPassword)
                        .textContentType(authMode == .signUp ? .newPassword : .password)
                        .padding(10)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))

                    if let error = store.authErrorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if let resetSentMessage {
                        Text(resetSentMessage)
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#059669"))
                    }

                    Button {
                        resetSentMessage = nil
                        Task {
                            let success: Bool
                            if authMode == .signUp {
                                success = await store.signUpWithEmail(
                                    name: authName,
                                    email: authEmail,
                                    password: authPassword
                                )
                            } else {
                                success = await store.signInWithEmail(
                                    email: authEmail,
                                    password: authPassword
                                )
                            }
                            if success {
                                authPassword = ""
                            }
                        }
                    } label: {
                        HStack {
                            if store.isAuthLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text(authMode == .signUp ? "Create Account & Sync" : "Sign In")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(
                            canSubmitAuth ? Color(hex: "#10B981") : Color.gray.opacity(0.4),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmitAuth || store.isAuthLoading)

                    if authMode == .signIn && !authEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("Forgot Password?") {
                            Task {
                                let sent = await store.sendPasswordReset(email: authEmail.trimmingCharacters(in: .whitespacesAndNewlines))
                                if sent {
                                    resetSentMessage = "Password reset link sent to \(authEmail)."
                                }
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: "#059669"))
                    }
                }
                .padding(.vertical, 6)
            }
        } header: {
            Text("Account & Cloud Sync")
        } footer: {
            if !store.isSignedIn {
                Text("Sign in with email and password to back up and sync your grocery lists to Cloud Firestore.")
            }
        }
    }

    private var canSubmitAuth: Bool {
        let emailOK = authEmail.contains("@") && authEmail.contains(".")
        let passwordOK = authPassword.count >= 6
        if authMode == .signUp {
            return !authName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && emailOK && passwordOK
        }
        return emailOK && passwordOK
    }

    // MARK: - Household & Kitchen Preferences

    private var kitchenPreferencesSection: some View {
        Section {
            Stepper(value: $store.householdSize, in: 1...10) {
                HStack {
                    Label("Household Size", systemImage: "person.2.fill")
                    Spacer()
                    Text("\(store.householdSize) \(store.householdSize == 1 ? "person" : "people")")
                        .foregroundStyle(.secondary)
                }
            }

            Picker(selection: $store.dietaryPreference) {
                ForEach(DietaryPreference.allCases) { pref in
                    Text(pref.rawValue).tag(pref)
                }
            } label: {
                Label("Dietary Preference", systemImage: "leaf.fill")
            }
        } header: {
            Text("Kitchen Preferences")
        } footer: {
            Text("Sprout AI uses your household size and diet to tailor pack sizes and recipe ingredients.")
        }
    }

    // MARK: - AI & Privacy

    private var aiAndPrivacySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("AI & Data Privacy", systemImage: "hand.raised.fill")
                    .font(.subheadline.weight(.medium))
                Text("Your lists are stored locally and synced to Firebase Firestore when signed in. Only prompts, list items, and photos you submit to Sprout AI are sent to \(store.selectedProvider.rawValue).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        } header: {
            Text("AI Assistant")
        }
    }

    // MARK: - Data Management

    private var dataManagementSection: some View {
        Section {
            Button {
                showClearChatAlert = true
            } label: {
                Label("Clear AI Chat History", systemImage: "bubble.left.and.exclamationmark.bubble.right")
            }
            .disabled(store.messages.isEmpty)

            Button(role: .destructive) {
                showDeleteAllAlert = true
            } label: {
                Label("Delete Account", systemImage: "trash.fill")
            }
        } header: {
            Text("Data & Storage")
        } footer: {
            Text("Deleting your account removes all your saved lists, and this option is irreversible.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About Sprout") {
            HStack {
                Text("Version")
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Helpers

    private var editProfileSheet: some View {
        NavigationStack {
            Form {
                Section("Display Name") {
                    TextField("Full Name", text: $draftName)
                        .textContentType(.name)
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showEditProfileSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateProfile(name: draftName, email: store.userEmail)
                        showEditProfileSheet = false
                    }
                    .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0).uppercased() }.joined()
        return letters.isEmpty ? "S" : letters
    }
}

#Preview {
    let container = try! ModelContainer(for: PantryList.self, GroceryItem.self, StoredChatMessage.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let store = SproutStore()
    store.configure(with: container.mainContext)
    return SettingsView(store: store)
}
