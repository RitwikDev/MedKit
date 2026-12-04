//
//  AddVitalRecordTypeView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// A sheet for adding a record type, either from a preset or fully custom.
struct AddVitalRecordTypeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(VitalsViewModel.self) private var viewModel
    
    /// Fixed when the sheet opens, so the picker doesn't change while the sheet is dismissed after adding.
    private let availablePresets: [VitalPreset]
    
    /// nil means a custom record type.
    @State private var selectedPreset: VitalPreset?
    @State private var name: String = ""
    @State private var unit: String
    @State private var valueCount: Int = 1
    @State private var primaryLabel: String = ""
    @State private var secondaryLabel: String = ""
    
    init(availablePresets: [VitalPreset]) {
        self.availablePresets = availablePresets
        let initialPreset = availablePresets.first
        _selectedPreset = State(initialValue: initialPreset)
        _unit = State(initialValue: initialPreset?.defaultUnit ?? "")
    }
    
    private var recordTypeExists: Bool {
        if let selectedPreset {
            return viewModel.recordTypeExists(name: selectedPreset.localizedName, presetKey: selectedPreset.rawValue)
        }
        return viewModel.recordTypeExists(name: name)
    }
    
    private var isDoneButtonDisabled: Bool {
        if selectedPreset == nil && name.trimmedIsEmpty { return true }
        return recordTypeExists
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $selectedPreset) {
                    ForEach(availablePresets) { preset in
                        Label(preset.localizedName, systemImage: preset.systemImage)
                            .tag(Optional(preset))
                    }
                    Label("Custom", systemImage: "waveform.path.ecg")
                        .tag(VitalPreset?.none)
                }
                .pickerStyle(.inline)
                
                if let selectedPreset {
                    presetValues(for: selectedPreset)
                } else {
                    customFields
                }
                
                Section {
                    TextField("Unit", text: $unit)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Unit")
                } footer: {
                    if selectedPreset != nil {
                        Text("You can change the unit, for example to lb or °F.")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: selectedPreset) { _, preset in
                unit = preset?.defaultUnit ?? ""
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        saveRecordType()
                    }
                    .disabled(isDoneButtonDisabled)
                }
            }
            .navigationTitle("New Record Type")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    /// Read-only summary of what each entry of a preset records (e.g. Systolic and Diastolic).
    private func presetValues(for preset: VitalPreset) -> some View {
        Section("Values per Entry") {
            Text(preset.primaryLabel)
            if preset.valueCount > 1 {
                Text(preset.secondaryLabel)
            }
        }
    }
    
    @ViewBuilder
    private var customFields: some View {
        Section {
            TextField("Name", text: $name)
        } header: {
            Text("Name")
        } footer: {
            if recordTypeExists {
                Text("Another record with the same name already exists.")
                    .foregroundStyle(.red)
                    .font(.caption)
            }
        }
        
        Section("Values") {
            Picker("Values per Entry", selection: $valueCount) {
                Text("One").tag(1)
                Text("Two").tag(2)
            }
            .pickerStyle(.segmented)
            
            TextField("First Value Label (Optional)", text: $primaryLabel)
            
            if valueCount > 1 {
                TextField("Second Value Label (Optional)", text: $secondaryLabel)
            }
        }
    }
    
    private func saveRecordType() {
        let recordType: VitalRecordType
        if let selectedPreset {
            recordType = selectedPreset.makeRecordType(unit: unit.trimmed)
        } else {
            guard !name.trimmedIsEmpty else { return }
            recordType = VitalRecordType(
                name: name.trimmed,
                unit: unit.trimmed,
                valueCount: valueCount,
                primaryLabel: primaryLabel.trimmed,
                secondaryLabel: valueCount > 1 ? secondaryLabel.trimmed : ""
            )
        }
        
        // Dismiss first so the new row animates into the list while the sheet slides away.
        dismiss()
        viewModel.addRecordType(recordType)
    }
}

#Preview {
    AddVitalRecordTypeView(availablePresets: VitalPreset.allCases)
        .environment(VitalsViewModel())
}
