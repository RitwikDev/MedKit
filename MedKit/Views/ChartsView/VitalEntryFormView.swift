//
//  VitalEntryFormView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// A request to show `VitalEntryFormView` for a record type.
struct VitalEntrySheet: Identifiable {
    let id = UUID()
    let recordTypeId: UUID
    /// The entry to edit, or nil to add a new one.
    var entry: VitalEntry? = nil
}

/// A sheet for adding a new entry or editing an existing one.
struct VitalEntryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(VitalsViewModel.self) private var viewModel
    
    let recordType: VitalRecordType
    /// The entry being edited, or nil when adding a new one.
    let existingEntry: VitalEntry?
    
    @State private var date: Date
    // Values are edited as text and parsed with the current locale, so the binding never lags behind typing.
    @State private var value1Text: String
    @State private var value2Text: String
    @State private var note: String
    
    init(recordType: VitalRecordType, entry: VitalEntry? = nil) {
        self.recordType = recordType
        self.existingEntry = entry
        _date = State(initialValue: entry?.date ?? .now)
        _value1Text = State(initialValue: entry.map { VitalRecordType.format($0.value1) } ?? "")
        _value2Text = State(initialValue: entry?.value2.map { VitalRecordType.format($0) } ?? "")
        _note = State(initialValue: entry?.note ?? "")
    }
    
    private var value1: Double? { Self.parse(value1Text) }
    private var value2: Double? { Self.parse(value2Text) }
    
    private var isDoneButtonDisabled: Bool {
        if value1 == nil { return true }
        return recordType.hasSecondaryValue && value2 == nil
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Date & Time", selection: $date, in: ...Date.now)
                }
                
                Section {
                    valueField(label: recordType.displayPrimaryLabel, text: $value1Text)
                    
                    if recordType.hasSecondaryValue {
                        valueField(label: recordType.displaySecondaryLabel, text: $value2Text)
                    }
                } header: {
                    Text(recordType.unit.trimmedIsEmpty ? String(localized: "Values") : recordType.unit)
                }
                
                Section("Note") {
                    TextField("Note (Optional)", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardToolbar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        saveEntry()
                    }
                    .disabled(isDoneButtonDisabled)
                }
            }
            .navigationTitle(existingEntry == nil ? String(localized: "New Entry") : String(localized: "Edit Entry"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    private func valueField(label: String, text: Binding<String>) -> some View {
        LabeledContent(label) {
            TextField(label, text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
    
    private func saveEntry() {
        guard let value1 else { return }
        
        let entry = VitalEntry(
            id: existingEntry?.id ?? UUID(),
            date: date,
            value1: value1,
            value2: recordType.hasSecondaryValue ? value2 : nil,
            note: note
        )
        
        // Dismiss first so the entry animates into the list while the sheet slides away.
        dismiss()
        viewModel.saveEntry(entry, to: recordType.id)
    }
    
    /// Parses a locale-formatted number (e.g. "36,6" or "36.6"), returning nil when it isn't a finite number.
    static func parse(_ text: String) -> Double? {
        guard !text.trimmedIsEmpty,
              let value = try? Double(text.trimmed, format: .number),
              value.isFinite else { return nil }
        return value
    }
}

#Preview {
    VitalEntryFormView(recordType: VitalPreset.bloodPressure.makeRecordType())
        .environment(VitalsViewModel())
}
