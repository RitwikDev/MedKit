import Testing
import Foundation
@testable import MedKit

struct MVMMocks {
    class MockMedicineListItemManager: MedicineListItemManagerProtocol {
        var mockedList: [MedicineListItemModel] = []
        var updateStockQuantityCalled = false
        var shouldThrow = false
        var lastSortOn: MedicineListSortOptionsEnum?

        func fetchMedicineList(sortOn: MedicineListSortOptionsEnum) throws -> [MedicineListItemModel] {
            lastSortOn = sortOn
            if shouldThrow {
                throw NSError(domain: "TestError", code: 1)
            }
            return mockedList
        }
        
        func updateStockQuantity(medicineId: UUID, quantity: Float, dosage: DosageModel?) {
            updateStockQuantityCalled = true
        }
    }
    
    class MockMedicineReadManager: MedicineReadManagerProtocol {
        var fetchShoppingListMock: [Medicine] = []
        var fetchByIdMock: Medicine? = nil
        var fetchByIdCalled = false
        var fetchByIdError: Error = AppError.medicineNotFound

        func fetchShoppingList() throws -> [Medicine] {
            return fetchShoppingListMock
        }

        func fetchById(_ id: UUID) throws -> Medicine {
            fetchByIdCalled = true
            if let mock = fetchByIdMock { return mock }
            throw fetchByIdError
        }
    }
}

@Suite
@MainActor
struct MedicineViewModelTests {
    
    @Test
    func fetchAllMedicines_success() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let mockReadManager = MVMMocks.MockMedicineReadManager()
        
        let expectedItem = MedicineListItemModel(
            id: UUID(),
            name: "Paracetamol",
            strengthAmount: 500,
            strengthUnit: "mg",
            stock: nil,
            dosage: nil,
            expiryDate: nil,
            tags: [],
            isOnShoppingList: false,
            isShared: false
        )
        mockListManager.mockedList = [expectedItem]
        
        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )
        
        #expect(viewModel.medicines.count == 1)
        #expect(viewModel.medicines.first?.name == "Paracetamol")
    }
    
    @Test
    func fetchAllMedicines_withoutSortKeepsLastSortOrder() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: MVMMocks.MockMedicineReadManager()
        )

        viewModel.fetchAllMedicines(sortOn: .expiryAscending)
        viewModel.fetchAllMedicines()

        #expect(mockListManager.lastSortOn == .expiryAscending)
    }

    @Test
    func getById_success() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let mockReadManager = MVMMocks.MockMedicineReadManager()
        
        let medicineId = UUID()
        let expectedMedicine = Medicine(
            id: medicineId,
            name: "Aspirin",
            manufacturedDate: nil,
            expiryDate: nil,
            strengthAmount: nil,
            strengthUnit: "",
            composition: [],
            dosage: nil,
            stock: nil,
            isOnShoppingList: false,
            tags: [],
            customFields: [],
            doseLogs: []
        )
        mockReadManager.fetchByIdMock = expectedMedicine
        
        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )
        
        let result = viewModel.getById(medicineId)
        #expect(result?.name == "Aspirin")
        #expect(mockReadManager.fetchByIdCalled == true)
    }

    @Test
    func getById_notFoundSetsNotFoundMessage() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let mockReadManager = MVMMocks.MockMedicineReadManager()

        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )

        let result = viewModel.getById(UUID())
        #expect(result == nil)
        #expect(viewModel.errorMessage == AppError.medicineNotFound.errorDescription)
    }

    @Test
    func getById_otherErrorSetsFetchFailedMessage() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let mockReadManager = MVMMocks.MockMedicineReadManager()
        mockReadManager.fetchByIdError = NSError(domain: "MockError", code: 1)

        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )

        let result = viewModel.getById(UUID())
        #expect(result == nil)
        #expect(viewModel.errorMessage == AppError.databaseFetchFailed.errorDescription)
    }

    @Test
    func updateStockQuantity() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        let mockReadManager = MVMMocks.MockMedicineReadManager()
        
        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )
        
        viewModel.updateStockQuantity(medicineId: UUID(), quantity: 10, dosage: nil)
        
        #expect(mockListManager.updateStockQuantityCalled == true)
    }
    
    @Test
    func fetchAllMedicines_errorSetsUserFriendlyMessage() {
        let mockListManager = MVMMocks.MockMedicineListItemManager()
        mockListManager.shouldThrow = true
        let mockReadManager = MVMMocks.MockMedicineReadManager()
        
        let viewModel = MedicineViewModel(
            listItemManager: mockListManager,
            readManager: mockReadManager
        )
        #expect(viewModel.errorMessage == AppError.databaseFetchFailed.errorDescription)
    }
}
