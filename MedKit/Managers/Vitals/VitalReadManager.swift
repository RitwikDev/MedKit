//
//  VitalReadManager.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import CoreData
import Foundation

class VitalReadManager: VitalReadManagerProtocol {
    static let shared: VitalReadManager = .init()
    
    private let context: NSManagedObjectContext
    
    private init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.context = context
    }
    
    func fetchAllRecordTypes() throws -> [VitalRecordType] {
        let request: NSFetchRequest<VitalRecordTypeEntity> = VitalRecordTypeEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id != nil")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \VitalRecordTypeEntity.createdDate, ascending: true)]
        
        return try context.fetch(request).map { mapToStruct(entity: $0) }
    }
    
    func fetchRecordType(id: UUID) throws -> VitalRecordType {
        let request: NSFetchRequest<VitalRecordTypeEntity> = VitalRecordTypeEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        
        guard let entity = try context.fetch(request).first else {
            throw AppError.vitalNotFound
        }
        
        return mapToStruct(entity: entity)
    }
    
    private func mapToStruct(entity: VitalRecordTypeEntity) -> VitalRecordType {
        // Presets define their own value count; custom types are clamped to 1...2.
        let valueCount = entity.presetKey.flatMap(VitalPreset.init(rawValue:))?.valueCount
            ?? max(1, min(2, Int(entity.valueCount)))
        let entryEntities = entity.entries as? Set<VitalEntryEntity> ?? []
        
        let entries = entryEntities.compactMap { entryEntity -> VitalEntry? in
            // Entries without an id can't be edited or deleted, so they're skipped.
            guard let id = entryEntity.id else { return nil }
            return VitalEntry(
                id: id,
                date: entryEntity.date ?? .distantPast,
                value1: entryEntity.value1,
                value2: valueCount > 1 ? entryEntity.value2 : nil,
                note: entryEntity.note ?? ""
            )
        }.sorted { $0.date > $1.date }
        
        return VitalRecordType(
            id: entity.id ?? UUID(),
            name: entity.name ?? "",
            unit: entity.unit ?? "",
            valueCount: valueCount,
            primaryLabel: entity.primaryLabel ?? "",
            secondaryLabel: entity.secondaryLabel ?? "",
            presetKey: entity.presetKey,
            createdDate: entity.createdDate ?? .distantPast,
            entries: entries
        )
    }
    
    #if DEBUG
    /// Creates a fresh instance specifically for testing with an in-memory context.
    /// Do not use in production code; use `.shared` instead.
    static func createForTesting(context: NSManagedObjectContext) -> VitalReadManager {
        return VitalReadManager(context: context)
    }
    #endif
}
