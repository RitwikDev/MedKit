//
//  NavigationPathEnum.swift
//  MedKit
//
//  Created by Ritwik Dev on 30/05/26.
//

import Foundation
import SwiftUI

enum NavigationPathEnum: Hashable {
    case medicineForm(for: Medicine)
    case ingredientForm(for: Ingredient, medicineEditorViewModel: MedicineEditorViewModel)
    case medicineDosage(for: DosageModel, medicineEditorViewModel: MedicineEditorViewModel)
    case addCustomFields(medicineEditorViewModel: MedicineEditorViewModel)
    case documentPreview(document: Document)
    case zoomablePhotoView(image: UIImage)
    case readOnlyMedicineForm(for: Medicine)
    case vitalRecordDetail(id: UUID)
    case vitalChart(id: UUID)
    
    /// The ID of the item this screen shows, used to close it when that item is deleted.
    var itemID: UUID? {
        switch self {
        case .medicineForm(let medicine), .readOnlyMedicineForm(let medicine):
            medicine.id
        case .vitalRecordDetail(let id):
            id
        default:
            nil
        }
    }
    
    /// The screen for this route, which keeps its `RouteState` while it stays open.
    var destination: some View {
        screen
            .environment(\.screenRoute, self)
    }
    
    @ViewBuilder
    private var screen: some View {
        switch self {
        case .medicineForm(let medicine):
            MedicineFormRoute(medicine: medicine)
                .keyboardToolbar()
        case .ingredientForm(let ingredient, let medicineEditorViewModel):
            IngredientEntryView(ingredient: ingredient, medicineEditorViewModel: medicineEditorViewModel)
                .keyboardToolbar()
        case .medicineDosage(let dosage, let medicineEditorViewModel):
            DosageView(dosage: dosage, medicineEditorViewModel: medicineEditorViewModel)
                .keyboardToolbar()
        case .addCustomFields(let medicineEditorViewModel):
            MedicineCustomFieldStepperView(medicineEditorViewModel: medicineEditorViewModel)
                .keyboardToolbar()
        case .documentPreview(let document):
            DocumentPreviewView(document: document)
                .ignoresSafeArea()
        case .zoomablePhotoView(let photo):
            ZoomablePhotoView(photo: photo)
                .ignoresSafeArea()
        case .readOnlyMedicineForm(for: let medicine):
            ReadOnlyMedicineFormView(medicine: medicine)
        case .vitalRecordDetail(let id):
            VitalRecordDetailView(recordTypeId: id)
        case .vitalChart(let id):
            VitalChartView(recordTypeId: id)
        }
    }
}
