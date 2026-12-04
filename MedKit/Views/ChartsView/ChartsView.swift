//
//  ChartsView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// The Charts tab: lists the vitals the user tracks.
struct ChartsView: View {
    @Environment(VitalsViewModel.self) private var viewModel
    
    /// This tab's own navigation history, so pushing here doesn't also push onto the Medicines tab.
    @State private var router = NavigationRouter()
    @State private var isAddRecordTypeSheetPresented: Bool = false
    @State private var recordTypeToDelete: VitalRecordType?
    @State private var showDeleteAlert: Bool = false
    
    private var backgroundColour: Color {
        Color(uiColor: .secondarySystemBackground)
    }
    
    /// Presets the user hasn't added yet, offered in the add sheet.
    private var availablePresets: [VitalPreset] {
        VitalPreset.allCases.filter { !viewModel.recordTypeExists(name: $0.localizedName, presetKey: $0.rawValue) }
    }
    
    var body: some View {
        @Bindable var routerBindable = router
        NavigationStack(path: $routerBindable.path) {
            Group {
                if viewModel.recordTypes.isEmpty {
                    ScrollView {
                        emptyView
                    }
                    .defaultScrollAnchor(.center)
                } else {
                    List {
                        ForEach(viewModel.recordTypes) { recordType in
                            NavigationLink(value: NavigationPathEnum.vitalRecordDetail(id: recordType.id)) {
                                VitalRecordTypeRowView(recordType: recordType)
                            }
                            // Not destructive and no full swipe, so the row stays put until deletion is confirmed.
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button {
                                    confirmDeletion(of: recordType)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(.red)
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    confirmDeletion(of: recordType)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Charts")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isAddRecordTypeSheetPresented = true
                    } label: {
                        Label("Add Record Type", systemImage: "plus")
                    }
                }
            }
            .refreshable {
                viewModel.fetchAllRecordTypes()
            }
            .sheet(isPresented: $isAddRecordTypeSheetPresented) {
                AddVitalRecordTypeView(availablePresets: availablePresets)
            }
            .alert("Delete Record", isPresented: $showDeleteAlert, presenting: recordTypeToDelete) { recordType in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    viewModel.deleteRecordType(id: recordType.id)
                }
            } message: { recordType in
                Text("All entries in \(recordType.displayName) will be deleted. You cannot undo this action.")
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
            .background(backgroundColour)
        }
        // Screens pushed from this tab navigate within this tab's own stack.
        .environment(router)
    }
    
    private var emptyView: some View {
        EmptyEntryView(text: "No Records Added")
            .foregroundStyle(.secondary)
            .font(.title3)
            .fontWeight(.black)
            .frame(maxWidth: .infinity)
    }
    
    private func confirmDeletion(of recordType: VitalRecordType) {
        recordTypeToDelete = recordType
        showDeleteAlert = true
    }
}

/// A row in the Charts list showing a record type and its latest value.
struct VitalRecordTypeRowView: View {
    let recordType: VitalRecordType
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: recordType.systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(recordType.displayName)
                    .font(.headline)
                
                if let latestEntry = recordType.latestEntry {
                    Text(recordType.formattedValue(of: latestEntry))
                        .font(.subheadline)
                    Text(latestEntry.date, format: .dateTime.day().month().year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    EmptyEntryView(text: "No entries")
                        .font(.subheadline)
                }
            }
        }
    }
}

#Preview {
    ChartsView()
        .environment(VitalsViewModel())
}
