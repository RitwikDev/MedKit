import Testing
import Foundation
import CoreData
@testable import MedKit

@Suite
@MainActor
struct VitalManagerTests {
    
    /// The persistence controller is stored so the container outlives every test that uses its context.
    private let pc = PersistenceController.createForTesting(inMemory: true)
    
    private func makeManagers() -> (VitalReadManager, VitalWriteManager, NSManagedObjectContext) {
        let context = pc.container.viewContext
        return (
            VitalReadManager.createForTesting(context: context),
            VitalWriteManager.createForTesting(context: context),
            context
        )
    }
    
    @Test
    func saveRecordTypeAndEntries_roundTrip() throws {
        let (readManager, writeManager, _) = makeManagers()
        let recordType = VitalPreset.bloodPressure.makeRecordType()
        try writeManager.saveRecordType(recordType)
        
        let older = VitalEntry(date: .now.addingTimeInterval(-3600), value1: 120, value2: 80, note: "Morning")
        let newer = VitalEntry(date: .now, value1: 130, value2: 85)
        try writeManager.saveEntry(older, to: recordType.id)
        try writeManager.saveEntry(newer, to: recordType.id)
        
        let fetched = try readManager.fetchRecordType(id: recordType.id)
        #expect(fetched.presetKey == VitalPreset.bloodPressure.rawValue)
        #expect(fetched.valueCount == 2)
        #expect(fetched.unit == "mmHg")
        #expect(fetched.entries.map(\.id) == [newer.id, older.id])
        #expect(fetched.entries.last?.value2 == 80)
        #expect(fetched.entries.last?.note == "Morning")
        #expect(fetched.latestEntry?.id == newer.id)
    }
    
    @Test
    func saveEntry_updatesExistingEntry() throws {
        let (readManager, writeManager, _) = makeManagers()
        let recordType = VitalPreset.heartRate.makeRecordType()
        try writeManager.saveRecordType(recordType)
        
        var entry = VitalEntry(value1: 70)
        try writeManager.saveEntry(entry, to: recordType.id)
        entry.value1 = 75
        try writeManager.saveEntry(entry, to: recordType.id)
        
        let fetched = try readManager.fetchRecordType(id: recordType.id)
        #expect(fetched.entries.count == 1)
        #expect(fetched.entries.first?.value1 == 75)
        // Single-value types never expose a second value.
        #expect(fetched.entries.first?.value2 == nil)
    }
    
    @Test
    func saveEntry_unknownRecordTypeThrows() throws {
        let (_, writeManager, _) = makeManagers()
        #expect(throws: AppError.vitalNotFound) {
            try writeManager.saveEntry(VitalEntry(value1: 1), to: UUID())
        }
    }
    
    @Test
    func deleteRecordType_cascadesToEntries() throws {
        let (readManager, writeManager, context) = makeManagers()
        let recordType = VitalPreset.weight.makeRecordType()
        try writeManager.saveRecordType(recordType)
        try writeManager.saveEntry(VitalEntry(value1: 70), to: recordType.id)
        
        try writeManager.deleteRecordType(id: recordType.id)
        
        #expect(try readManager.fetchAllRecordTypes().isEmpty)
        #expect(try context.count(for: VitalEntryEntity.fetchRequest()) == 0)
        #expect(throws: AppError.vitalNotFound) {
            try readManager.fetchRecordType(id: recordType.id)
        }
    }
    
    @Test
    func deleteAllRecordTypes_removesEverythingIncludingEntries() throws {
        let (readManager, writeManager, context) = makeManagers()
        let weight = VitalPreset.weight.makeRecordType()
        let heartRate = VitalPreset.heartRate.makeRecordType()
        try writeManager.saveRecordType(weight)
        try writeManager.saveRecordType(heartRate)
        try writeManager.saveEntry(VitalEntry(value1: 70), to: weight.id)
        try writeManager.saveEntry(VitalEntry(value1: 65), to: heartRate.id)
        
        try writeManager.deleteAllRecordTypes()
        
        #expect(try readManager.fetchAllRecordTypes().isEmpty)
        #expect(try context.count(for: VitalEntryEntity.fetchRequest()) == 0)
    }
    
    @Test
    func deleteEntry_removesOnlyThatEntry() throws {
        let (readManager, writeManager, _) = makeManagers()
        let recordType = VitalPreset.bloodGlucose.makeRecordType()
        try writeManager.saveRecordType(recordType)
        let first = VitalEntry(value1: 90)
        let second = VitalEntry(value1: 110)
        try writeManager.saveEntry(first, to: recordType.id)
        try writeManager.saveEntry(second, to: recordType.id)
        
        try writeManager.deleteEntry(id: first.id)
        
        let fetched = try readManager.fetchRecordType(id: recordType.id)
        #expect(fetched.entries.map(\.id) == [second.id])
    }
}
