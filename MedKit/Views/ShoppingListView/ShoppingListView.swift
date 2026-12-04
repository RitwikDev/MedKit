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
        Color(uiColor: .secondarySystemBackground)
    }
    
    var body: some View {
        NavigationSplitView(preferredCompactColumn: router.preferredCompactColumn) {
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
                                router.show(.readOnlyMedicineForm(for: medicine))
                            } label: {
                                ShoppingListItemView(medicine: medicine)
                            }
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            .listRowBackground(Color.clear)
                        }
                        .onDelete(perform: performOnDelete)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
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
            .onChange(of: viewModel.items.map(\.id)) { oldIDs, newIDs in
                router.dismissDetailIfRemoved(oldIDs: oldIDs, newIDs: newIDs)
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
            .background(backgroundColour)
            .splitListColumn()
        } detail: {
            SplitDetailColumn {
                ContentUnavailableView("Select a Medicine", systemImage: "cart")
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
