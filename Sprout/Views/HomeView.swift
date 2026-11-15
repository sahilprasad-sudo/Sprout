import SwiftData
import SwiftUI

struct HomeView: View {
    @Bindable var store: SproutStore
    var namespace: Namespace.ID
    var onOpenAI: () -> Void
    var onOpenCart: () -> Void
    var onOpenSettings: () -> Void = {}

    @State private var quickItemName: String = ""
    @State private var quickItemUnit: String = ""
    @State private var speechService = SpeechRecognizerService()
    @State private var showNewListSheet = false
    @State private var newListName = ""
    @State private var selectedTemplate: ListTemplate?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    topHeader
                    listSwitcherRow
                    heroListCard
                    quickAddBar
                    pantryStaplesStrip
                    aiPicksSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 110)
            }

            floatingBottomBar
        }
        .sheet(isPresented: $showNewListSheet) {
            newListSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color(hex: "#10B981"))

                VStack(alignment: .leading, spacing: 1) {
                    Text("Sprout")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Indian Kitchen List")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Menu {
                ForEach(LLMProvider.allCases) { provider in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            store.selectedProvider = provider
                        }
                    } label: {
                        Label(
                            "\(provider.rawValue) (\(provider.modelDisplayName))",
                            systemImage: store.selectedProvider == provider ? "checkmark" : provider.badgeIcon
                        )
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.selectedProvider.badgeIcon)
                        .font(.caption.weight(.semibold))
                    Text(store.selectedProvider.rawValue)
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(Color(hex: "#10B981"))
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Color(hex: "#10B981").opacity(0.16), in: Capsule())
            }

            Button(action: onOpenCart) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "checklist")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)

                    if store.pendingCount > 0 {
                        Text("\(store.pendingCount)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 17, height: 17)
                            .background(Color(hex: "#10B981"), in: Circle())
                            .offset(x: 3, y: -3)
                    }
                }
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

    // MARK: - List Switcher Pills

    private var listSwitcherRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.lists) { list in
                    let isSelected = list.id == store.activeList?.id
                    Button {
                        store.selectList(list)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: list.icon)
                                .font(.caption2.weight(.bold))
                            Text(list.name)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? Color(hex: list.accentHex) : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .shadow(color: .black.opacity(isSelected ? 0.1 : 0.04), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showNewListSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.caption2.weight(.bold))
                        Text("New List")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(Color(hex: "#10B981"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(hex: "#10B981").opacity(0.16), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Hero List Card

    private var heroListCard: some View {
        Group {
            if store.isInitialLoading {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#10B981").opacity(0.75), Color(hex: "#059669").opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: 196)
                    .shimmer(active: true)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text((store.activeList?.name ?? "MY WEEKLY LIST").uppercased())
                                .font(.caption2.weight(.bold))
                                .tracking(1.1)
                                .foregroundStyle(.white.opacity(0.82))

                            Text(store.activeListItems.isEmpty
                                 ? "Your list is empty"
                                 : "\(store.pendingCount) to buy • \(store.checkedCount) done")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                                .contentTransition(.numericText())
                        }

                        Spacer()

                        HStack(spacing: 8) {
                            ShareLink(item: store.formattedShareText()) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(.white.opacity(0.2), in: Circle())
                            }

                            Button {
                                Task { await store.refreshAIPicks() }
                            } label: {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(.white.opacity(0.2), in: Circle())
                                    .rotationEffect(.degrees(store.isRefreshingPicks ? 360 : 0))
                                    .animation(
                                        store.isRefreshingPicks
                                            ? .linear(duration: 1).repeatForever(autoreverses: false)
                                            : .default,
                                        value: store.isRefreshingPicks
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !store.activeListItems.isEmpty {
                        ProgressView(value: store.completionProgress)
                            .tint(.white)
                            .background(.white.opacity(0.25), in: Capsule())
                    }

                    HStack(spacing: 12) {
                        HStack(spacing: -10) {
                            ForEach(Array(store.activeListItems.prefix(4).enumerated()), id: \.element.id) { index, item in
                                Text(item.emoji)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(Color.white, in: Circle())
                                    .overlay(Circle().stroke(Color(hex: "#059669"), lineWidth: 2))
                                    .opacity(item.isChecked ? 0.65 : 1.0)
                                    .zIndex(Double(4 - index))
                            }
                        }

                        if store.activeListItems.count > 4 {
                            Text("+\(store.activeListItems.count - 4)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.white.opacity(0.22), in: Capsule())
                        }

                        Spacer()

                        Button(action: onOpenCart) {
                            HStack(spacing: 6) {
                                Text("Open List")
                                    .font(.subheadline.weight(.semibold))
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(Color(hex: "#065F46"))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.white, in: Capsule())
                            .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(22)
                .background(
                    ZStack {
                        LinearGradient(
                            colors: [Color(hex: store.activeList?.accentHex ?? "#10B981"), Color(hex: "#047857")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )

                        Circle()
                            .fill(.white.opacity(0.12))
                            .frame(width: 170, height: 170)
                            .offset(x: 130, y: -60)

                        Circle()
                            .fill(.white.opacity(0.08))
                            .frame(width: 110, height: 110)
                            .offset(x: 110, y: 70)
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: Color(hex: "#10B981").opacity(0.25), radius: 16, y: 8)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
    }

    // MARK: - Quick Add Bar with Voice Dictation

    private var quickAddBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TextField("Add item (e.g. Dahi, Jeera)...", text: $quickItemName)
                    .font(.subheadline)
                    .submitLabel(.done)
                    .onSubmit(submitQuickItem)

                TextField("Qty", text: $quickItemUnit)
                    .font(.caption)
                    .frame(width: 52)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 6)
                    .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button {
                    speechService.toggleRecording { text in
                        quickItemName = text
                    }
                } label: {
                    Image(systemName: speechService.isRecording ? "waveform.circle.fill" : "mic.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(speechService.isRecording ? .red : Color(hex: "#10B981"))
                        .frame(width: 34, height: 34)
                        .background(
                            speechService.isRecording ? Color.red.opacity(0.15) : Color(hex: "#10B981").opacity(0.16),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)

                Button(action: submitQuickItem) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(
                            quickItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.gray.opacity(0.35)
                                : Color(hex: "#10B981"),
                            in: Circle()
                        )
                }
                .disabled(quickItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)

            if let speechErr = speechService.errorMessage {
                Text(speechErr)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func submitQuickItem() {
        speechService.stopRecording()
        let trimmed = quickItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addCustomItem(name: trimmed, unitNote: quickItemUnit)
        quickItemName = ""
        quickItemUnit = ""
    }

    // MARK: - Pantry Staples ("At Home") Strip

    @ViewBuilder
    private var pantryStaplesStrip: some View {
        if !store.pantryStaples.isEmpty && !store.isInitialLoading {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Pantry Staples (At Home)")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    Text("Tap if running low")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.pantryStaples) { staple in
                            Button {
                                store.toggleRunningLow(staple)
                            } label: {
                                HStack(spacing: 7) {
                                    Text(staple.emoji)
                                        .font(.body)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(staple.name)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(staple.isRunningLow ? "Running Low • Added" : "In Stock")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(staple.isRunningLow ? .orange : Color(hex: "#059669"))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(
                                    staple.isRunningLow ? Color.orange.opacity(0.16) : Color(uiColor: .secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(staple.isRunningLow ? Color.orange.opacity(0.4) : Color.clear, lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - AI Picks Section

    private var aiPicksSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Color(hex: "#10B981"))
                    Text("Sprout AI Picks")
                        .font(.headline.weight(.bold))
                }

                Spacer()

                Button {
                    Task { await store.refreshAIPicks() }
                } label: {
                    Text(store.isRefreshingPicks ? "Curating..." : "Refresh AI")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: "#10B981"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: "#10B981").opacity(0.16), in: Capsule())
                }
                .disabled(store.isRefreshingPicks)
            }

            if let error = store.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }

            if store.isInitialLoading || store.isRefreshingPicks {
                VStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                            .frame(height: 76)
                            .shimmer(active: true)
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(store.aiPicks) { item in
                        GroceryPickRow(
                            item: item,
                            isAdded: store.isInActiveList(item),
                            onToggle: { store.toggleSuggestedItem(item) }
                        )
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: - Floating Bottom Bar

    private var floatingBottomBar: some View {
        HStack(spacing: 24) {
            Button {
                // Already on Home
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Home")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(Color(hex: "#059669"))
            }
            .buttonStyle(.plain)

            Button(action: onOpenAI) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 17, weight: .bold))
                    Text("Ask AI")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 13)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#10B981"), Color(hex: "#059669")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .matchedGeometryEffect(id: "aiButton", in: namespace)
                .shadow(color: Color(hex: "#10B981").opacity(0.35), radius: 12, y: 5)
            }
            .buttonStyle(.plain)

            Button(action: onOpenCart) {
                VStack(spacing: 3) {
                    Image(systemName: "checklist")
                        .font(.system(size: 18, weight: .semibold))
                    Text("My List")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
        .padding(.bottom, 8)
    }

    // MARK: - New List Sheet

    private var newListSheet: some View {
        NavigationStack {
            Form {
                Section("List Name") {
                    TextField("e.g. Sunday Party, Hostel Ration", text: $newListName)
                }

                Section("Optional Starter Template") {
                    ForEach(store.listTemplates) { template in
                        Button {
                            selectedTemplate = selectedTemplate?.id == template.id ? nil : template
                            if newListName.isEmpty {
                                newListName = template.name
                            }
                        } label: {
                            HStack {
                                Label(template.name, systemImage: template.icon)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selectedTemplate?.id == template.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color(hex: "#10B981"))
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Create Kitchen List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showNewListSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        store.createList(name: newListName, template: selectedTemplate)
                        newListName = ""
                        selectedTemplate = nil
                        showNewListSheet = false
                    }
                    .disabled(newListName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct GroceryPickRow: View {
    let item: SuggestedItemDTO
    let isAdded: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(item.emoji)
                .font(.title2)
                .frame(width: 50, height: 50)
                .background(Color(hex: item.accentHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text("•")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)

                    Text(item.unitNote)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: "#059669"))
                }
            }

            Spacer()

            Button(action: onToggle) {
                HStack(spacing: 4) {
                    Image(systemName: isAdded ? "checkmark" : "plus")
                        .font(.caption.weight(.bold))
                    Text(isAdded ? "In List" : "Add")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(isAdded ? .white : Color(hex: "#10B981"))
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(
                    isAdded ? Color(hex: "#10B981") : Color(hex: "#10B981").opacity(0.16),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }
}

#Preview {
    @Previewable @Namespace var ns
    let container = try! ModelContainer(for: PantryList.self, GroceryItem.self, StoredChatMessage.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let store = SproutStore()
    store.configure(with: container.mainContext)
    store.isInitialLoading = false
    return HomeView(store: store, namespace: ns, onOpenAI: {}, onOpenCart: {})
}
