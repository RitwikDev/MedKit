//
//  VitalRecordDetailView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// Shows a record type's entries in a Form, with options to add entries and view them as a chart.
struct VitalRecordDetailView: View {
    @Environment(VitalsViewModel.self) private var viewModel
    @Environment(NavigationRouter.self) private var router
    
    let recordTypeId: UUID
    
    @State private var isAddEntrySheetPresented: Bool = false
    @State private var entryBeingEdited: VitalEntry? = nil
    @State private var showDeleteAlert: Bool = false
    /// Set when the user confirms deletion. The record is deleted once this view has finished popping,
    /// so it doesn't briefly show "Record Not Found" and the row animates out of the list instead.
    @State private var isDeletingRecord: Bool = false
    
    /// Looked up on every render so edits and iCloud syncs show immediately.
    private var recordType: VitalRecordType? {
        viewModel.recordType(withId: recordTypeId)
    }
    
    var body: some View {
        Group {
            if let recordType {
                content(for: recordType)
            } else {
                // The record was deleted, possibly on another device.
                ContentUnavailableView("Record Not Found", systemImage: "exclamationmark.magnifyingglass")
            }
        }
        .navigationTitle(recordType?.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            if isDeletingRecord {
                viewModel.deleteRecordType(id: recordTypeId)
            }
        }
    }
    
    private func content(for recordType: VitalRecordType) -> some View {
        Form {
            Section("Summary") {
                LabeledContent("Latest") {
                    if let latestEntry = recordType.latestEntry {
                        Text(recordType.formattedValue(of: latestEntry))
                    } else {
                        EmptyEntryView(text: "No entries")
                    }
                }
                
                LabeledContent("Entries", value: recordType.entries.count, format: .number)
                
                if !recordType.unit.trimmedIsEmpty {
                    LabeledContent("Unit", value: recordType.unit)
                }
            }
            
            Section("Entries") {
                if recordType.entries.isEmpty {
                    EmptyEntryView(text: "Tap + to add your first entry.")
                } else {
                    ForEach(recordType.entries) { entry in
                        Button {
                            entryBeingEdited = entry
                        } label: {
                            VitalEntryRowView(recordType: recordType, entry: entry)
                        }
                        .tint(.primary)
                        // A single measurement, so it's deleted straight away without confirmation.
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                viewModel.deleteEntry(id: entry.id, from: recordType.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            
            Section {
                Button("Delete Record", role: .destructive) {
                    showDeleteAlert = true
                }
            }
        }
        .alert("Delete Record", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                isDeletingRecord = true
                router.pop()
            }
        } message: {
            Text("All entries in \(recordType.displayName) will be deleted. You cannot undo this action.")
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    router.navigate(to: .vitalChart(id: recordType.id))
                } label: {
                    Label("View Chart", systemImage: "chart.xyaxis.line")
                }
                .disabled(recordType.entries.isEmpty)
                
                Button {
                    isAddEntrySheetPresented = true
                } label: {
                    Label("Add Entry", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddEntrySheetPresented) {
            VitalEntryFormView(recordType: recordType)
        }
        .sheet(item: $entryBeingEdited) { entry in
            VitalEntryFormView(recordType: recordType, entry: entry)
        }
    }
}

/// A row showing one entry's date-time, value and note.
struct VitalEntryRowView: View {
    let recordType: VitalRecordType
    let entry: VitalEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.date, format: .dateTime.day().month().year().hour().minute())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(recordType.formattedValue(of: entry))
                    .fontWeight(.semibold)
            }
            
            if !entry.note.trimmedIsEmpty {
                Text(entry.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        VitalRecordDetailView(recordTypeId: UUID())
    }
    .environment(VitalsViewModel())
    .environment(NavigationRouter())
}
