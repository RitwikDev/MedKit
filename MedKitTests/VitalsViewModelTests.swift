import Testing
import Foundation
@testable import MedKit

struct VVMMocks {
    class MockVitalReadManager: VitalReadManagerProtocol {
        var recordTypes: [VitalRecordType] = []
        var shouldThrow = false
        
        func fetchAllRecordTypes() throws -> [VitalRecordType] {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            return recordTypes
        }
        
        func fetchRecordType(id: UUID) throws -> VitalRecordType {
            guard let recordType = recordTypes.first(where: { $0.id == id }) else {
                throw AppError.vitalNotFound
            }
            return recordType
        }
    }
    
    /// Writes straight into the read mock so the view model's refreshes see the changes.
    class MockVitalWriteManager: VitalWriteManagerProtocol {
        let store: MockVitalReadManager
        var shouldThrow = false
        var deletedEntryIds: [UUID] = []
        
        init(store: MockVitalReadManager) {
            self.store = store
        }
        
        func saveRecordType(_ recordType: VitalRecordType) throws {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            store.recordTypes.append(recordType)
        }
        
        func deleteRecordType(id: UUID) throws {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            store.recordTypes.removeAll { $0.id == id }
        }
        
        func deleteAllRecordTypes() throws {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            store.recordTypes.removeAll()
        }
        
        func saveEntry(_ entry: VitalEntry, to recordTypeID: UUID) throws {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            guard let index = store.recordTypes.firstIndex(where: { $0.id == recordTypeID }) else {
                throw AppError.vitalNotFound
            }
            store.recordTypes[index].entries.removeAll { $0.id == entry.id }
            store.recordTypes[index].entries.insert(entry, at: 0)
        }
        
        func deleteEntry(id: UUID) throws {
            if shouldThrow { throw NSError(domain: "TestError", code: 1) }
            deletedEntryIds.append(id)
            for index in store.recordTypes.indices {
                store.recordTypes[index].entries.removeAll { $0.id == id }
            }
        }
    }
}

@Suite
@MainActor
struct VitalsViewModelTests {
    
    private func makeViewModel() -> (VitalsViewModel, VVMMocks.MockVitalReadManager, VVMMocks.MockVitalWriteManager) {
        let readManager = VVMMocks.MockVitalReadManager()
        let writeManager = VVMMocks.MockVitalWriteManager(store: readManager)
        let viewModel = VitalsViewModel(readManager: readManager, writeManager: writeManager)
        return (viewModel, readManager, writeManager)
    }
    
    @Test
    func fetchAllRecordTypes_failureSetsError() {
        let readManager = VVMMocks.MockVitalReadManager()
        readManager.shouldThrow = true
        let viewModel = VitalsViewModel(
            readManager: readManager,
            writeManager: VVMMocks.MockVitalWriteManager(store: readManager)
        )
        
        #expect(viewModel.errorMessage == AppError.databaseFetchFailed.errorDescription)
    }
    
    @Test
    func addRecordType_refreshesList() {
        let (viewModel, _, _) = makeViewModel()
        
        viewModel.addRecordType(VitalPreset.bloodPressure.makeRecordType())
        
        #expect(viewModel.recordTypes.count == 1)
        #expect(viewModel.recordTypes.first?.preset == .bloodPressure)
    }
    
    @Test
    func addRecordType_failureSetsError() {
        let (viewModel, _, writeManager) = makeViewModel()
        writeManager.shouldThrow = true
        
        viewModel.addRecordType(VitalPreset.weight.makeRecordType())
        
        #expect(viewModel.recordTypes.isEmpty)
        #expect(viewModel.errorMessage == AppError.vitalSaveFailed.errorDescription)
    }
    
    @Test
    func recordTypeExists_matchesPresetOrName() {
        let (viewModel, _, _) = makeViewModel()
        viewModel.addRecordType(VitalPreset.heartRate.makeRecordType())
        viewModel.addRecordType(VitalRecordType(name: "Peak Flow", unit: "L/min"))
        
        #expect(viewModel.recordTypeExists(name: "anything", presetKey: VitalPreset.heartRate.rawValue))
        #expect(viewModel.recordTypeExists(name: "  peak flow "))
        #expect(!viewModel.recordTypeExists(name: "Weight", presetKey: VitalPreset.weight.rawValue))
    }
    
    @Test
    func saveEntry_addsAndEditsEntry() {
        let (viewModel, _, _) = makeViewModel()
        let recordType = VitalPreset.bloodGlucose.makeRecordType()
        viewModel.addRecordType(recordType)
        
        var entry = VitalEntry(value1: 95)
        viewModel.saveEntry(entry, to: recordType.id)
        entry.value1 = 100
        viewModel.saveEntry(entry, to: recordType.id)
        
        let entries = viewModel.recordType(withId: recordType.id)?.entries
        #expect(entries?.count == 1)
        #expect(entries?.first?.value1 == 100)
    }
    
    @Test
    func saveEntry_missingRecordTypeSetsNotFoundError() {
        let (viewModel, _, _) = makeViewModel()
        
        viewModel.saveEntry(VitalEntry(value1: 1), to: UUID())
        
        #expect(viewModel.errorMessage == AppError.vitalNotFound.errorDescription)
    }
    
    @Test
    func deleteRecordType_removesOnlyThatRecord() {
        let (viewModel, readManager, _) = makeViewModel()
        let weight = VitalPreset.weight.makeRecordType()
        viewModel.addRecordType(weight)
        viewModel.addRecordType(VitalPreset.temperature.makeRecordType())
        
        viewModel.deleteRecordType(id: weight.id)
        
        #expect(viewModel.recordTypes.map(\.preset) == [.temperature])
        #expect(readManager.recordTypes.map(\.preset) == [.temperature])
    }
    
    @Test
    func deleteRecordType_failureRestoresRecordAndSetsError() {
        let (viewModel, _, writeManager) = makeViewModel()
        let weight = VitalPreset.weight.makeRecordType()
        viewModel.addRecordType(weight)
        writeManager.shouldThrow = true
        
        viewModel.deleteRecordType(id: weight.id)
        
        #expect(viewModel.recordTypes.map(\.id) == [weight.id])
        #expect(viewModel.errorMessage == AppError.vitalDeleteFailed.errorDescription)
    }
    
    @Test
    func saveEntry_keepsEntriesNewestFirst() {
        let (viewModel, _, _) = makeViewModel()
        let recordType = VitalPreset.heartRate.makeRecordType()
        viewModel.addRecordType(recordType)
        let older = VitalEntry(date: .now.addingTimeInterval(-3600), value1: 60)
        let newer = VitalEntry(date: .now, value1: 70)
        
        viewModel.saveEntry(newer, to: recordType.id)
        viewModel.saveEntry(older, to: recordType.id)
        
        #expect(viewModel.recordType(withId: recordType.id)?.entries.map(\.id) == [newer.id, older.id])
    }
    
    @Test
    func deleteEntry_removesOnlyThatEntry() {
        let (viewModel, _, writeManager) = makeViewModel()
        let recordType = VitalPreset.bloodGlucose.makeRecordType()
        viewModel.addRecordType(recordType)
        let first = VitalEntry(value1: 90)
        let second = VitalEntry(value1: 110)
        viewModel.saveEntry(first, to: recordType.id)
        viewModel.saveEntry(second, to: recordType.id)
        
        viewModel.deleteEntry(id: first.id, from: recordType.id)
        
        #expect(viewModel.recordType(withId: recordType.id)?.entries.map(\.id) == [second.id])
        #expect(writeManager.deletedEntryIds == [first.id])
    }
    
    @Test
    func deleteEntry_failureRestoresEntryAndSetsError() {
        let (viewModel, _, writeManager) = makeViewModel()
        let recordType = VitalPreset.bloodGlucose.makeRecordType()
        viewModel.addRecordType(recordType)
        let entry = VitalEntry(value1: 90)
        viewModel.saveEntry(entry, to: recordType.id)
        writeManager.shouldThrow = true
        
        viewModel.deleteEntry(id: entry.id, from: recordType.id)
        
        #expect(viewModel.recordType(withId: recordType.id)?.entries.map(\.id) == [entry.id])
        #expect(viewModel.errorMessage == AppError.vitalDeleteFailed.errorDescription)
    }
    
    @Test
    func deleteRecordTypes_atOffsets() {
        let (viewModel, _, _) = makeViewModel()
        viewModel.addRecordType(VitalPreset.weight.makeRecordType())
        viewModel.addRecordType(VitalPreset.temperature.makeRecordType())
        
        viewModel.deleteRecordTypes(at: IndexSet(integer: 0))
        
        #expect(viewModel.recordTypes.map(\.preset) == [.temperature])
    }
    
    @Test
    func deleteAllRecordTypes_clearsList() {
        let (viewModel, readManager, _) = makeViewModel()
        viewModel.addRecordType(VitalPreset.weight.makeRecordType())
        viewModel.addRecordType(VitalPreset.temperature.makeRecordType())
        
        viewModel.deleteAllRecordTypes()
        
        #expect(viewModel.recordTypes.isEmpty)
        #expect(readManager.recordTypes.isEmpty)
    }
    
    @Test
    func deleteAllRecordTypes_failureRestoresListAndSetsError() {
        let (viewModel, _, writeManager) = makeViewModel()
        viewModel.addRecordType(VitalPreset.weight.makeRecordType())
        writeManager.shouldThrow = true
        
        viewModel.deleteAllRecordTypes()
        
        #expect(viewModel.recordTypes.count == 1)
        #expect(viewModel.errorMessage == AppError.vitalDeleteFailed.errorDescription)
    }
    
    @Test
    func bloodPressurePreset_alwaysHasTwoValues() {
        var recordType = VitalPreset.bloodPressure.makeRecordType()
        #expect(recordType.hasSecondaryValue)
        #expect(recordType.displayPrimaryLabel == VitalPreset.bloodPressure.primaryLabel)
        #expect(recordType.displaySecondaryLabel == VitalPreset.bloodPressure.secondaryLabel)
        
        // Even if a stored value count is wrong, the preset decides.
        recordType.valueCount = 1
        #expect(recordType.hasSecondaryValue)
    }
}
