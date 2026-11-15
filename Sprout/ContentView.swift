import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var store = SproutStore()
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
}

#Preview("Light") {
    ContentView()
        .modelContainer(for: [PantryList.self, GroceryItem.self, StoredChatMessage.self], inMemory: true)
}

#Preview("Dark") {
    ContentView()
        .modelContainer(for: [PantryList.self, GroceryItem.self, StoredChatMessage.self], inMemory: true)
        .preferredColorScheme(.dark)
}
