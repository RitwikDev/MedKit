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
        AdaptiveSplitView {
            Group {
                if viewModel.recordTypes.isEmpty {
                    ScrollView {
                        emptyView
                    }
                    .defaultScrollAnchor(.center)
                } else {
                    List {
                        ForEach(viewModel.recordTypes) { recordType in
                            Button {
                                router.show(.vitalRecordDetail(id: recordType.id))
                            } label: {
                                VitalRecordTypeRowView(recordType: recordType)
                            }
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
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            .listRowBackground(Color.clear)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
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
            .onChange(of: viewModel.recordTypes.map(\.id)) { oldIDs, newIDs in
                router.dismissDetailIfRemoved(oldIDs: oldIDs, newIDs: newIDs)
            }
            .alert("Delete Record", isPresented: $showDeleteAlert, presenting: recordTypeToDelete) { recordType in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    viewModel.deleteRecordType(id: recordType.id)
                }
            } message: { recordType in
                Text("All entries in \(recordType.displayName) will be deleted. You cannot undo this action.")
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
        } placeholder: {
            ContentUnavailableView("Select a Record", systemImage: "chart.xyaxis.line")
        }
        // Sheets are presented from outside the list + detail layout, which is rebuilt when switching between
        // one and two columns (e.g. folding an iPhone Duo), so they stay open with what's been entered.
        .sheet(isPresented: $isAddRecordTypeSheetPresented) {
            AddVitalRecordTypeView(availablePresets: availablePresets)
        }
        .sheet(item: $router.vitalEntrySheet) { sheet in
            if let recordType = viewModel.recordType(withId: sheet.recordTypeId) {
                VitalEntryFormView(recordType: recordType, entry: sheet.entry)
            }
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

#Preview {
    ChartsView()
        .environment(VitalsViewModel())
}
