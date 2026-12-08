//
//  MedicineFormView.swift
//  MedKit
//
//  Created by Rishik Dev on 19/05/26.
//

import PDFKit
import SwiftUI
import CloudKit

struct CloudShareContext: Identifiable {
    let id = UUID()
    let share: CKShare?
    let container: CKContainer?
}

struct MedicineFormView: View {
    let medicine: Medicine

    @Environment(NavigationRouter.self) private var router
    @State private var medicineEditorViewModel: MedicineEditorViewModel
    @State private var showAlert: Bool = false
    @State private var activeShareContext: CloudShareContext? = nil
    
    private var isNewMedicine: Bool {
        medicine.name.trimmedIsEmpty
    }
    
    private var navigationTitle: Text {
        isNewMedicine ? Text("New Medicine") : Text(medicine.name)
    }
        
    init(medicine: Medicine, editor: MedicineEditorViewModel? = nil) {
        self.medicine = medicine
        self._medicineEditorViewModel = State(initialValue: editor ?? .init(medicine: medicine))
    }
    
    var body: some View {
        Form {
            Group {
                NameSectionView(name: $medicineEditorViewModel.medicine.name)
                
                StrengthSectionView(
                    amount: $medicineEditorViewModel.medicine.strengthAmount,
                    unit: $medicineEditorViewModel.medicine.strengthUnit
                )
                
                DatesSectionView(
                    manufacturedDate: $medicineEditorViewModel.medicine.manufacturedDate,
                    expiryDate: $medicineEditorViewModel.medicine.expiryDate
                )
                
                CompositionSectionView()
                
                StockSectionView()
                
                DosageSectionView(dosage: $medicineEditorViewModel.medicine.dosage)
                
                TagsSectionView()
                
                CustomFieldsSectionView()
            }
        }
        .environment(medicineEditorViewModel)
        .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if (!isNewMedicine) {
                        Menu {
                            shareSheet
                        } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
                    
                    Button("Save") {
                        do {
                            try handleSave()
                        } catch {
                            showAlert.toggle()
                        }
                    }
                }
        }
        .alert(
            isNewMedicine ? Text("Failed to save medicine") : Text("Failed to save \(medicine.name)"),
            isPresented: $showAlert
        ) {
            Button("Dismiss", role: .cancel) { showAlert = false }
        } message: {
            if let errorMessage = medicineEditorViewModel.errorMessage {
                Text(errorMessage)
            } else {
                Text("Something went wrong.")
            }
        }
        .sheet(item: $activeShareContext) { context in
            CloudSharingView(medicine: medicine, share: context.share, container: context.container)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(navigationTitle)
    }
    
    private var shareSheet: some View {
        VStack {
            ShareLink(
                item: MedicinePDFExporter(medicine: medicine),
                preview: SharePreview("\(medicine.name)", image: Image(systemName: "doc.richtext"))
            ) {
                Label("Export as PDF", systemImage: "document.badge.arrow.up.fill")
            }
            
            Button {
                if let (share, container) = MedicineWriteManager.shared.fetchExistingShare(for: medicine) {
                    activeShareContext = CloudShareContext(share: share, container: container)
                } else {
                    activeShareContext = CloudShareContext(share: nil, container: nil)
                }
            } label: {
                Label("Share", systemImage: "person.crop.circle.badge.plus")
            }
            .disabled(isNewMedicine)
        }
    }
    
    private func handleSave() throws {
        try medicineEditorViewModel.saveMedicine()
        router.popToRoot()
    }
}

/// Opens the medicine form with the router's editor for it, so unsaved edits survive the layout switching
/// between one and two columns (e.g. folding an iPhone Duo), which rebuilds the form.
struct MedicineFormRoute: View {
    let medicine: Medicine
    @Environment(NavigationRouter.self) private var router

    var body: some View {
        MedicineFormView(medicine: medicine, editor: router.medicineEditor(for: medicine))
    }
}

#Preview {
    NavigationStack {
        MedicineFormView(medicine: .init())
    }
    .environment(GlobalDataViewModel())
    .environment(MedicineEditorViewModel())
    .environment(NavigationRouter())
}
