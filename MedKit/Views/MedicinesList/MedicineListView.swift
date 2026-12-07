//
//  MedicineListView.swift
//  MedKit
//
//  Created by Ritwik Dev on 17/05/26.
//

import SwiftData
import SwiftUI
import NotificationCenter

struct MedicineListView: View {
    @Environment(\.colorScheme) private var colourScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(GlobalDataViewModel.self) private var globalDataViewModel
    @Environment(MedicineViewModel.self) private var medicineViewModel
    @Environment(NavigationRouter.self) private var router
    @Environment(NotificationViewModel.self) private var notificationViewModel
    
    @State private var tabBarVisibility: Visibility = .automatic
    @State private var searchQuery: String = ""
    @State private var selectedTags: Set<UUID> = []
    @State private var showOnlyExpiringSoon: Bool = false
    @State private var sortSelection: MedicineListSortOptionsEnum = .nameAscending
    @State private var isControlsSheetOpen: Bool = false
        
    @State private var medicineToDelete: MedicineListItemModel?
    @State private var showDeleteAlert: Bool = false
    
    private var medicines: [MedicineListItemModel] {
        return medicineViewModel.medicines.filter { medicine in
            let tagIds = Set(medicine.tags.map { $0.id })
            
            let searchMatches = searchQuery.trimmedIsEmpty ||
            medicine.name.localizedCaseInsensitiveContains(searchQuery.trimmed)
            
            let hasTags = selectedTags.isEmpty || !selectedTags.intersection(tagIds).isEmpty
            
            let expirationMatches = !showOnlyExpiringSoon || medicine.isExpiringSoon
            
            return searchMatches && hasTags && expirationMatches
        }
    }
    
    /// True when the split view is collapsed to one column with a medicine on top, so the tab bar should hide.
    private var isShowingCollapsedDetail: Bool {
        horizontalSizeClass == .compact && router.compactColumn == .detail
    }
    
    private var backgroundColour: Color {
        Color(uiColor: .secondarySystemBackground)
    }
    
    var body: some View {
        @Bindable var medicineViewModel = medicineViewModel
        
        NavigationSplitView(preferredCompactColumn: router.preferredCompactColumn) {
            VStack {
                if (medicineViewModel.medicines.isEmpty) {
                    ScrollView {
                        EmptyMedicineListView()
                    }
                    .defaultScrollAnchor(.center)
                } else {
                    if (medicines.isEmpty) {
                        EmptyEntryView(text: "No medicines found")
                            .foregroundStyle(.secondary)
                            .font(.title3)
                            .fontWeight(.black)
                    } else {
                        List {
                            ForEach(medicines) { medicine in
                                MedicineListItemView(
                                    medicine: medicine
                                )
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button {
                                        medicineToDelete = medicine
                                        showDeleteAlert = true
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(.red)
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        medicineViewModel.toggleShoppingList(for: medicine.id)
                                    } label: {
                                        Label(medicine.isOnShoppingList ? "Remove from List" : "Add to List", systemImage: medicine.isOnShoppingList ? "cart.badge.minus" : "cart.badge.plus")
                                    }
                                    .tint(medicine.isOnShoppingList ? .red : .blue)
                                }
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowBackground(Color.clear)
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .environment(medicineViewModel)
            .onAppear {
                fetchData()
                requestNotificationAuthorisation()
            }
            .refreshable {
                fetchData()
            }
            .onReceive(NotificationCenter.default.publisher(for: NotificationManager.dataDidChangeNotification)) { _ in
                fetchData()
            }
            .toolbar {
                ToolbarItemGroup(placement: .confirmationAction) {
                    NewMedicineToolbarItemView()
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    MedicineListControlsView(isDrawerOpen: $isControlsSheetOpen)
                }
            }
            .onChange(of: isShowingCollapsedDetail, initial: true) { _, newValue in
                withAnimation(.bouncy(duration: 5)) {
                    tabBarVisibility = newValue ? .hidden : .automatic
                }
            }
            .onChange(of: medicineViewModel.medicines.map(\.id)) { oldIDs, newIDs in
                router.dismissDetailIfRemoved(oldIDs: oldIDs, newIDs: newIDs)
            }
            .onChange(of: sortSelection) { _, newValue in
                medicineViewModel.fetchAllMedicines(sortOn: sortSelection)
            }
            .navigationTitle("Medicines")
            .toolbar(tabBarVisibility, for: .tabBar)
            .alert("Delete Medicine", isPresented: $showDeleteAlert, presenting: medicineToDelete) { medicine in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    if let index = medicineViewModel.medicines.firstIndex(where: { $0.id == medicine.id }) {
                        deleteMedicine(at: IndexSet(integer: index))
                    }
                }
            } message: { medicine in
                Text("Are you sure you want to delete \(medicine.name)?")
            }
            .alert(
                "Error",
                isPresented: Binding(
                    get: { medicineViewModel.errorMessage != nil },
                    set: { if !$0 { medicineViewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    medicineViewModel.errorMessage = nil
                }
            } message: {
                if let errorMsg = medicineViewModel.errorMessage {
                    Text(errorMsg)
                }
            }
            .background(backgroundColour)
            .splitListColumn()
        } detail: {
            SplitDetailColumn {
                ContentUnavailableView("Select a Medicine", systemImage: "pills")
            }
        }
        .searchable(text: $searchQuery)
        .sheet(isPresented: $isControlsSheetOpen) {
            MedicineListControlsSheetView(
                isPresented: $isControlsSheetOpen,
                selectedTags: $selectedTags,
                showOnlyExpiringSoon: $showOnlyExpiringSoon,
                sortSelection: $sortSelection
            )
            .interactiveDismissDisabled()
        }
        // Full screen in every layout, so the camera isn't squeezed into the detail column.
        .background {
            // Pass the value, not a binding, so reading it here makes this view update when it changes.
            ScannerPresenter(isPresented: router.isScannerPresented, router: router)
        }
    }
    
    private func deleteMedicine(at offset: IndexSet) {
        withAnimation {
            medicineViewModel.deleteMedicine(at: offset)
        }
    }
    
    private func fetchData() {
        medicineViewModel.fetchAllMedicines(sortOn: sortSelection)
        globalDataViewModel.fetchAllData()
    }
    
    private func requestNotificationAuthorisation() {
        notificationViewModel.requestAuthorisation()
    }
}

#Preview {
    MedicineListView()
        .environment(GlobalDataViewModel())
        .environment(MedicineViewModel())
        .environment(NavigationRouter())
        .environment(NotificationViewModel(notificationManager: NotificationManager.shared))
}
