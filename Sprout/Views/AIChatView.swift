import PhotosUI
import SwiftData
import SwiftUI

struct AIChatView: View {
    @Bindable var store: SproutStore
    var namespace: Namespace.ID
    var onClose: () -> Void
    var onOpenCart: () -> Void

    @State private var inputText: String = ""
    @FocusState private var isInputFocused: Bool
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var speechService = SpeechRecognizerService()

    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topNavBar

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        if store.messages.isEmpty {
                            welcomeContent
                                .padding(.horizontal, 20)
                                .padding(.top, 16)
                                .padding(.bottom, 24)
                        } else {
                            LazyVStack(spacing: 16) {
                                ForEach(store.messages) { msg in
                                    ChatMessageBubble(
                                        message: msg,
                                        store: store
                                    )
                                    .id(msg.id)
                                }

                                if store.isGeneratingAI {
                                    TypingIndicatorBubble(provider: store.selectedProvider)
                                        .id("typingIndicator")
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 16)
                        }
                    }
                    .onChange(of: store.messages.count) { _, _ in
                        withAnimation(.easeOut(duration: 0.3)) {
                            if store.isGeneratingAI {
                                proxy.scrollTo("typingIndicator", anchor: .bottom)
                            } else if let lastID = store.messages.last?.id {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }

                bottomInputBar
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await store.scanParchiImage(data)
                }
                selectedPhotoItem = nil
            }
        }
    }

    // MARK: - Top Navigation

    private var topNavBar: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: "#10B981"))
                        .matchedGeometryEffect(id: "aiButton", in: namespace)

                    Text("Sprout AI")
                        .font(.headline.weight(.bold))
                }

                Text("Powered by \(store.selectedProvider.modelDisplayName)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                ForEach(LLMProvider.allCases) { provider in
                    Button {
                        store.selectedProvider = provider
                    } label: {
                        Label(
                            "\(provider.rawValue) • \(provider.modelDisplayName)",
                            systemImage: store.selectedProvider == provider ? "checkmark" : provider.badgeIcon
                        )
                    }
                }
            } label: {
                Text(store.selectedProvider.rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(hex: "#10B981"))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(hex: "#10B981").opacity(0.16), in: Capsule())
            }

            if !store.messages.isEmpty {
                Button {
                    store.resetChat()
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onOpenCart) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "checklist")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                        if store.pendingCount > 0 {
                            Text("\(store.pendingCount)")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 15, height: 15)
                                .background(Color(hex: "#10B981"), in: Circle())
                                .offset(x: 3, y: -3)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    // MARK: - Welcome State

    private var welcomeContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Namaste! 👋")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Text("What should we add to\nyour kitchen list?")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineSpacing(2)
            }
            .padding(.top, 8)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                QuickActionCard(
                    title: "Plan Weekly Ration",
                    subtitle: "Dal, atta & daily kitchen staples",
                    icon: "wand.and.stars",
                    tint: Color(hex: "#10B981")
                ) {
                    triggerPrompt("Suggest 4 everyday Indian weekly ration essentials to add to my kitchen list")
                }

                QuickActionCard(
                    title: "Dish → Ingredients",
                    subtitle: "Turn any recipe into a list",
                    icon: "fork.knife",
                    tint: Color(hex: "#F59E0B")
                ) {
                    triggerPrompt("I want to cook Chole Bhature and Boondi Raita. List the ingredients I need.")
                }

                QuickActionCard(
                    title: "Cook With My Stock",
                    subtitle: "Meals from what's at home",
                    icon: "frying.pan.fill",
                    tint: Color(hex: "#6366F1")
                ) {
                    triggerPrompt("What 3 Indian meals can I cook right now using my in-stock pantry items? Only list missing items.")
                }

                QuickActionCard(
                    title: "Healthy Desi Swaps",
                    subtitle: "Millets, makhana & protein picks",
                    icon: "arrow.left.arrow.right.circle.fill",
                    tint: Color(hex: "#EC4899")
                ) {
                    triggerPrompt("Suggest 4 healthy Indian kitchen swaps to add to my current list")
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Try Hinglish, voice, or parchi scan 📸")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                FlowPromptLayout(prompts: store.trendingPrompts) { promptText in
                    triggerPrompt(promptText)
                }
            }
        }
    }

    // MARK: - Bottom Input Bar (Photo Scan + Voice + Send)

    private var bottomInputBar: some View {
        HStack(spacing: 8) {
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                Image(systemName: "camera.viewfinder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(hex: "#10B981"))
                    .frame(width: 40, height: 40)
                    .background(Color(hex: "#10B981").opacity(0.16), in: Circle())
            }
            .disabled(store.isGeneratingAI)

            TextField("Type in English or Hinglish...", text: $inputText, axis: .vertical)
                .lineLimit(1...4)
                .font(.subheadline)
                .focused($isInputFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.05), radius: 8, y: 2)

            Button {
                speechService.toggleRecording { text in
                    inputText = text
                }
            } label: {
                Image(systemName: speechService.isRecording ? "waveform.circle.fill" : "mic.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(speechService.isRecording ? .red : Color(hex: "#10B981"))
                    .frame(width: 40, height: 40)
                    .background(
                        speechService.isRecording ? Color.red.opacity(0.15) : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Circle()
                    )
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
            }

            Button {
                speechService.stopRecording()
                let text = inputText
                inputText = ""
                isInputFocused = false
                triggerPrompt(text)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(
                        inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isGeneratingAI
                            ? Color.gray.opacity(0.35)
                            : Color(hex: "#10B981"),
                        in: Circle()
                    )
            }
            .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isGeneratingAI)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private func triggerPrompt(_ prompt: String) {
        Task {
            await store.sendPrompt(prompt)
        }
    }
}

// MARK: - Supporting Chat Views

private struct QuickActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)

                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
            .padding(14)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(tint.opacity(0.08))
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(tint.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct FlowPromptLayout: View {
    let prompts: [TrendingPrompt]
    let onSelect: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
            ForEach(prompts) { item in
                Button {
                    onSelect(item.prompt)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.icon)
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#10B981"))
                        Text(item.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                    .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct ChatMessageBubble: View {
    let message: StoredChatMessage
    @Bindable var store: SproutStore

    var body: some View {
        let items = message.suggestedItems
        VStack(alignment: message.isUser ? .trailing : .leading, spacing: 10) {
            HStack {
                if message.isUser { Spacer(minLength: 48) }

                VStack(alignment: .leading, spacing: 6) {
                    Text(message.text)
                        .font(.subheadline)
                        .foregroundStyle(message.isUser ? .white : .primary)

                    if let provider = message.providerUsed, !message.isUser {
                        Text(provider)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    message.isUser
                        ? AnyShapeStyle(LinearGradient(colors: [Color(hex: "#10B981"), Color(hex: "#059669")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .shadow(color: .black.opacity(0.04), radius: 6, y: 2)

                if !message.isUser { Spacer(minLength: 32) }
            }

            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    if items.count > 1 {
                        Button {
                            store.addAllSuggested(items)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "plus.circle.fill")
                                Text("Add All (\(items.count)) to \(store.activeList?.name ?? "List")")
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: "#10B981"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color(hex: "#10B981").opacity(0.16), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(items) { item in
                        let added = store.isInActiveList(item)
                        HStack(spacing: 12) {
                            Text(item.emoji)
                                .font(.title3)
                                .frame(width: 40, height: 40)
                                .background(Color(hex: item.accentHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.subheadline.weight(.semibold))
                                Text("\(item.subtitle) • \(item.unitNote)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Button {
                                store.toggleSuggestedItem(item)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: added ? "checkmark" : "plus")
                                        .font(.caption2.weight(.bold))
                                    Text(added ? "In List" : "Add")
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(added ? .white : Color(hex: "#10B981"))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(added ? Color(hex: "#10B981") : Color(hex: "#10B981").opacity(0.16), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
                    }
                }
                .padding(.trailing, 16)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }
}

private struct TypingIndicatorBubble: View {
    let provider: LLMProvider
    @State private var dotScale: CGFloat = 0.7

    var body: some View {
        HStack {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Color(hex: "#10B981"))
                            .frame(width: 7, height: 7)
                            .scaleEffect(dotScale)
                            .animation(
                                .easeInOut(duration: 0.55)
                                    .repeatForever(autoreverses: true)
                                    .delay(Double(index) * 0.15),
                                value: dotScale
                            )
                    }
                }
                Text("Asking \(provider.rawValue)...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
            .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
            .onAppear {
                dotScale = 1.15
            }

            Spacer()
        }
    }
}

#Preview {
    @Previewable @Namespace var ns
    let container = try! ModelContainer(for: PantryList.self, GroceryItem.self, StoredChatMessage.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let store = SproutStore()
    store.configure(with: container.mainContext)
    return AIChatView(store: store, namespace: ns, onClose: {}, onOpenCart: {})
}
