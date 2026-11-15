import SwiftData
import SwiftUI

struct CartSheetView: View {
    @Bindable var store: SproutStore
    @Environment(\.dismiss) private var dismiss

    @State private var newItemName = ""
    @State private var newItemUnit = ""
    @State private var selectedCategory = "Pantry"
    @State private var addAsStaple = false

    private let categories = ["Grains & Dal", "Dairy", "Veggies", "Spices & Chai", "Snacks", "Pantry"]

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    addItemBar

                    if store.activeListItems.isEmpty && store.pantryStaples.isEmpty {
                        emptyListView
                    } else {
                        List {
                            if !store.pendingItems.isEmpty {
                                Section("To Buy (\(store.pendingItems.count))") {
                                    ForEach(store.pendingItems) { item in
                                        listItemRow(item)
                                    }
                                }
                            }

                            if !store.checkedItems.isEmpty {
                                Section {
                                    ForEach(store.checkedItems) { item in
                                        listItemRow(item)
                                    }
                                } header: {
                                    HStack {
                                        Text("Checked Off (\(store.checkedItems.count))")
                                        Spacer()
                                        Button("Clear") {
                                            store.clearCheckedItems()
                                        }
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.red)
                                    }
                                }
                            }

                            if !store.pantryStaples.isEmpty {
                                Section("Pantry Staples (At Home)") {
                                    ForEach(store.pantryStaples) { staple in
                                        HStack(spacing: 12) {
                                            Text(staple.emoji)
                                                .font(.title3)

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(staple.name)
                                                    .font(.subheadline.weight(.semibold))
                                                Text(staple.unitNote)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer()

                                            Button {
                                                store.toggleRunningLow(staple)
                                            } label: {
                                                Text(staple.isRunningLow ? "Running Low" : "In Stock")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(staple.isRunningLow ? .orange : Color(hex: "#059669"))
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 5)
                                                    .background(
                                                        staple.isRunningLow ? Color.orange.opacity(0.15) : Color(hex: "#D1FAE5"),
                                                        in: Capsule()
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .swipeActions(edge: .trailing) {
                                            Button(role: .destructive) {
                                                store.removeItem(staple)
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                    }
                }
            }
            .navigationTitle(store.activeList?.name ?? "My Sprout List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: store.formattedShareText()) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var addItemBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                TextField("Add item (e.g. Besan, Haldi)...", text: $newItemName)
                    .font(.subheadline)
                    .submitLabel(.done)
                    .onSubmit(addItem)

                TextField("Qty (1 kg)", text: $newItemUnit)
                    .font(.caption)
                    .frame(width: 72)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 6)
                    .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))

                Button(action: addItem) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(
                            newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.gray.opacity(0.4)
                                : Color(hex: "#10B981")
                        )
                }
                .disabled(newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(categories, id: \.self) { category in
                            Button {
                                selectedCategory = category
                            } label: {
                                Text(category)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(selectedCategory == category ? .white : .secondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        selectedCategory == category
                                            ? Color(hex: "#10B981")
                                            : Color(uiColor: .tertiarySystemFill),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Toggle("Staple", isOn: $addAsStaple)
                    .toggleStyle(.button)
                    .font(.caption2.weight(.semibold))
                    .tint(Color(hex: "#059669"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func listItemRow(_ item: GroceryItem) -> some View {
        HStack(spacing: 12) {
            Button {
                store.toggleChecked(item)
            } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isChecked ? Color(hex: "#10B981") : .secondary)
            }
            .buttonStyle(.plain)

            Text(item.emoji)
                .font(.title3)
                .frame(width: 38, height: 38)
                .background(Color(hex: item.accentHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .opacity(item.isChecked ? 0.55 : 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(item.isChecked)
                    .foregroundStyle(item.isChecked ? .secondary : .primary)

                Text("\(item.unitNote) • \(item.category)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    store.updateQuantity(for: item, delta: -1)
                } label: {
                    Image(systemName: item.quantity == 1 ? "trash" : "minus")
                        .font(.caption2.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(Color.secondary.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)

                Text("\(item.quantity)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 16)

                Button {
                    store.updateQuantity(for: item, delta: 1)
                } label: {
                    Image(systemName: "plus")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color(hex: "#10B981"), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 3)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                store.removeItem(item)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var emptyListView: some View {
        ContentUnavailableView(
            "Your Kitchen List is Empty",
            systemImage: "checklist",
            description: Text("Add items above, pick from Sprout AI Picks, or ask Sprout AI to plan your weekly ration.")
        )
    }

    private func addItem() {
        let trimmed = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addCustomItem(name: trimmed, unitNote: newItemUnit, category: selectedCategory, isStaple: addAsStaple)
        newItemName = ""
        newItemUnit = ""
    }
}

#Preview {
    let container = try! ModelContainer(for: PantryList.self, GroceryItem.self, StoredChatMessage.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let store = SproutStore()
    store.configure(with: container.mainContext)
    return CartSheetView(store: store)
}
