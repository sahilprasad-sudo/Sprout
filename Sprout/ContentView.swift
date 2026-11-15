import SwiftData
import SwiftUI

enum SproutTab {
    case home
    case cooking
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var store = SproutStore()
    @State private var selectedTab: SproutTab = .home
    @State private var showAIChat = false
    @State private var showCartSheet = false
    @State private var showSettings = false
    @Namespace private var animationNamespace

    var body: some View {
        ZStack {
            if store.shouldShowAuthScreen {
                AuthView(store: store)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.96)),
                        removal: .move(edge: .bottom).combined(with: .opacity)
                    ))
            } else if showAIChat {
                AIChatView(
                    store: store,
                    namespace: animationNamespace,
                    onClose: {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                            showAIChat = false
                        }
                    },
                    onOpenCart: {
                        showCartSheet = true
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .bottom).combined(with: .opacity)
                ))
            } else {
                ZStack(alignment: .bottom) {
                    Group {
                        switch selectedTab {
                        case .home:
                            HomeView(
                                store: store,
                                namespace: animationNamespace,
                                onOpenAI: {
                                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                                        showAIChat = true
                                    }
                                },
                                onOpenCart: {
                                    showCartSheet = true
                                },
                                onOpenSettings: {
                                    showSettings = true
                                }
                            )
                        case .cooking:
                            CookingFeedView(
                                store: store,
                                onOpenSettings: {
                                    showSettings = true
                                }
                            )
                        }
                    }

                    floatingBottomBar
                }
                .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: store.shouldShowAuthScreen)
        .sheet(isPresented: $showCartSheet) {
            CartSheetView(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(store: store)
                .presentationDragIndicator(.visible)
        }
        .task {
            store.configure(with: modelContext)
            await store.finishInitialShimmer()
        }
    }

    private var floatingBottomBar: some View {
        HStack(spacing: 18) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    selectedTab = .home
                }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Home")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(selectedTab == .home ? Color(hex: "#059669") : .secondary)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    selectedTab = .cooking
                }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Cooking")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(selectedTab == .cooking ? Color(hex: "#059669") : .secondary)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                    showAIChat = true
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                    Text("Ask AI")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "#10B981"), Color(hex: "#059669")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .matchedGeometryEffect(id: "aiButton", in: animationNamespace)
                .shadow(color: Color(hex: "#10B981").opacity(0.35), radius: 12, y: 5)
            }
            .buttonStyle(.plain)

            Button {
                showCartSheet = true
            } label: {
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
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
        .padding(.bottom, 8)
    }
}

#Preview("Light") {
    ContentView()
        .modelContainer(for: [PantryList.self, GroceryItem.self, StoredChatMessage.self, CookingPost.self, CookingComment.self], inMemory: true)
}

#Preview("Dark") {
    ContentView()
        .modelContainer(for: [PantryList.self, GroceryItem.self, StoredChatMessage.self, CookingPost.self, CookingComment.self], inMemory: true)
        .preferredColorScheme(.dark)
}
