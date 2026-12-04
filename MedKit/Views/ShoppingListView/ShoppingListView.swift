//
//  ShoppingListView.swift
//  MedKit
//

import SwiftUI

struct ShoppingListView: View {
    @Environment(\.colorScheme) private var colourScheme
    @Environment(ShoppingListViewModel.self) private var viewModel

    /// This tab's own navigation history, so pushing here doesn't also push onto the Medicines tab.
    @State private var router = NavigationRouter()
    @State private var showConfirmationDialog: Bool = false
    
    private let pub = NotificationCenter.default.publisher(for: NotificationManager.dataDidChangeNotification)
    
    private var backgroundColour: Color {
        if (colourScheme == .light) {
            return Color(uiColor: .secondarySystemBackground)
        } else {
            return Color(uiColor: .systemBackground)
        }
    }
    
    var body: some View {
        @Bindable var routerBindable = router
        NavigationStack(path: $routerBindable.path) {
            VStack {
                if (viewModel.items.isEmpty) {
                    ScrollView {
                        EmptyShoppingListView()
                    }
                    .defaultScrollAnchor(.center)
                } else {
                    List {
                        ForEach(viewModel.items) { medicine in
                            Button {
                                router.navigate(to: .readOnlyMedicineForm(for: medicine))
                            } label: {
                                ShoppingListItemView(medicine: medicine)
                            }
                        }
                        .onDelete(perform: performOnDelete)
                    }
                }
            }
            .background(backgroundColour)
            .refreshable {
                viewModel.fetchShoppingList()
            }
            .navigationTitle("Shopping List")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    clearShoppingListButton
                }
            }
            .onAppear {
                viewModel.fetchShoppingList()
            }
            .onReceive(pub) { _ in
                viewModel.fetchShoppingList()
            }
            .navigationDestination(for: NavigationPathEnum.self) { destination in
                destination.destination
            }
            .alert(
                "Error",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    viewModel.errorMessage = nil
                }
            } message: {
                if let errorMsg = viewModel.errorMessage {
                    Text(errorMsg)
                }
            }
        }
        // Screens pushed from this tab navigate within this tab's own stack.
        .environment(router)
    }

    private var clearShoppingListButton: some View {
        Button(role: .destructive) {
            showConfirmationDialog.toggle()
        } label: {
            Label("Clear Shopping List", systemImage: "trash")
                .labelStyle(.iconOnly)
        }
        .disabled(viewModel.items.isEmpty)
        .confirmationDialog(
            "Clear shopping list?",
            isPresented: $showConfirmationDialog,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                handleClearShoppingList()
            } label: {
                Label("Clear", systemImage: "trash")
            }
        } message: {
            Text("You cannot undo this action.")
        }
    }
    
    private func performOnDelete(indexSet: IndexSet) {
        withAnimation {
            viewModel.removeFromShoppingList(at: indexSet)
        }
    }
    
    private func handleClearShoppingList() {
        withAnimation {
            viewModel.clearShoppingList()
        }
    }
}

#Preview {
    ShoppingListView()
        .environment(NavigationRouter())
        .environment(ShoppingListViewModel())
}
