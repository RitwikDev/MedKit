//
//  AddCustomFieldsView.swift
//  MedKit
//
//  Created by Ritwik Dev on 07/06/26.
//

import SwiftData
import SwiftUI

struct AddCustomFieldsView: View {
    @Binding var selectedCustomField: CustomField
    let medicineEditorViewModel: MedicineEditorViewModel

    @Environment(GlobalDataViewModel.self) private var globalDataViewModel
    @Environment(NavigationRouter.self) private var router: NavigationRouter?
    @Environment(\.screenRoute) private var screenRoute
    // Kept while the screen is rebuilt (see `RouteState`).
    @RouteState("isNewCustomFieldSheetPresented") private var isSheetPresented = false
    @RouteState("customFieldSearchText") private var searchText = ""
    
    init(selectedCustomField: Binding<CustomField>, medicineEditorViewModel: MedicineEditorViewModel) {
        self._selectedCustomField = selectedCustomField
        self.medicineEditorViewModel = medicineEditorViewModel
    }

    private var customFieldStructs: [CustomField] {
        globalDataViewModel.allCustomFields
    }
    
    var body: some View {
        VStack(spacing: 0) {
            availableCustomFields
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if #available(iOS 26.0, *) {
                    Button {
                        presentNewFieldSheet()
                    } label: {
                        Label("Create New", systemImage: "plus")
                    }
                    .buttonStyle(.glassProminent)
                } else {
                    Button {
                        presentNewFieldSheet()
                    } label: {
                        Label("Create New", systemImage: "plus")
                            .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .sheet(isPresented: $isSheetPresented) {
            CustomFieldDefinitionFormView(customField: $selectedCustomField)
        }
    }
    
    private func presentNewFieldSheet() {
        // Start the new field blank, rather than with what was typed the last time the sheet was open.
        if let router, let screenRoute {
            router.discardScreenStates(for: screenRoute, keys: CustomFieldDefinitionFormView.screenStateKeys)
        }
        isSheetPresented = true
    }
    
    var availableCustomFields: some View {
        Form {
            Section {
                SearchBarView(searchText: self.$searchText)
            }
            
            FilteredCustomFieldsList(
                medicineEditorViewModel: medicineEditorViewModel,
                searchText: $searchText,
                selectedCustomField: $selectedCustomField,
            )
        }
    }
}

#Preview {
    NavigationStack {
        AddCustomFieldsView(selectedCustomField: .constant(.init()), medicineEditorViewModel: .init())
            .environment(GlobalDataViewModel())
    }
}
