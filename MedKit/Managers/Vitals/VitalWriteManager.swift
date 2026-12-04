//
//  VitalWriteManager.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import CoreData
import Foundation

/// Persists vital record types and their entries.
/// Vitals are never shared, so new records always go to the private store.
class VitalWriteManager: VitalWriteManagerProtocol {
    static let shared = VitalWriteManager()
    
    private let context: NSManagedObjectContext
    private let privateStore: NSPersistentStore?
    
    private init(
        context: NSManagedObjectContext = PersistenceController.shared.container.viewContext,
        privateStore: NSPersistentStore? = PersistenceController.shared.privatePersistentStore
    ) {
        self.context = context
        self.privateStore = privateStore
    }
    
    // MARK: - Record Types
    
    func saveRecordType(_ recordType: VitalRecordType) throws {
        do {
            let entity: VitalRecordTypeEntity
            if let existing = try fetchRecordTypeEntity(id: recordType.id) {
                entity = existing
            } else {
                entity = try insertEntity(VitalRecordTypeEntity.self)
                // With both a private and a shared store loaded, be explicit about where new records live.
                if let privateStore {
                    context.assign(entity, to: privateStore)
                }
                entity.id = recordType.id
                entity.createdDate = recordType.createdDate
            }
            
            entity.name = recordType.name
            entity.unit = recordType.unit
            entity.valueCount = Int16(recordType.valueCount)
            entity.primaryLabel = recordType.primaryLabel
            entity.secondaryLabel = recordType.secondaryLabel
            entity.presetKey = recordType.presetKey
            
            if context.hasChanges {
                try context.save()
            }
        } catch {
            context.rollback()
            throw error
        }
    }
    
    /// Deletes a record type along with all its entries (cascade).
    func deleteRecordType(id: UUID) throws {
        do {
            if let entity = try fetchRecordTypeEntity(id: id) {
                context.delete(entity)
                try context.save()
            }
        } catch {
            // Discard the pending deletion so an unrelated later save doesn't commit it.
            context.rollback()
            throw error
        }
    }
    
    /// Deletes every record type, and with them all entries (cascade), so CloudKit syncs the deletions.
    func deleteAllRecordTypes() throws {
        let request: NSFetchRequest<VitalRecordTypeEntity> = VitalRecordTypeEntity.fetchRequest()
        // Only the objects are needed to delete them, not their properties.
        request.includesPropertyValues = false
        
        do {
            try context.fetch(request).forEach(context.delete)
            if context.hasChanges {
                try context.save()
            }
        } catch {
            // Discard the pending deletions so an unrelated later save doesn't commit them.
            context.rollback()
            throw error
        }
    }
    
    // MARK: - Entries
    
    func saveEntry(_ entry: VitalEntry, to recordTypeID: UUID) throws {
        do {
            guard let recordTypeEntity = try fetchRecordTypeEntity(id: recordTypeID) else {
                throw AppError.vitalNotFound
            }
            
            let request: NSFetchRequest<VitalEntryEntity> = VitalEntryEntity.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entry.id as CVarArg)
            request.fetchLimit = 1
            
            let entity: VitalEntryEntity
            if let existing = try context.fetch(request).first {
                entity = existing
            } else {
                entity = try insertEntity(VitalEntryEntity.self)
                // Entries must live in the same store as their record type.
                if let store = recordTypeEntity.objectID.persistentStore ?? privateStore {
                    context.assign(entity, to: store)
                }
                entity.id = entry.id
            }
            
            entity.date = entry.date
            entity.value1 = entry.value1
            entity.value2 = entry.value2 ?? 0
            entity.note = entry.note.trimmedIsEmpty ? nil : entry.note.trimmed
            entity.recordType = recordTypeEntity
            
            if context.hasChanges {
                try context.save()
            }
        } catch {
            context.rollback()
            throw error
        }
    }
    
    func deleteEntry(id: UUID) throws {
        let request: NSFetchRequest<VitalEntryEntity> = VitalEntryEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        
        do {
            if let entity = try context.fetch(request).first {
                context.delete(entity)
                try context.save()
            }
        } catch {
            context.rollback()
            throw error
        }
    }
    
    // MARK: - Helpers
    
    /// Inserts by entity name so the description comes from this context's own model.
    /// `Entity(context:)` looks the entity up by class, which is ambiguous when several models are
    /// loaded at once (e.g. in-memory stores in parallel tests) and can fail with error 134020.
    private func insertEntity<T: NSManagedObject>(_ type: T.Type) throws -> T {
        let entityName = String(describing: type)
        guard let entity = NSEntityDescription.insertNewObject(forEntityName: entityName, into: context) as? T else {
            throw AppError.vitalSaveFailed
        }
        return entity
    }
    
    private func fetchRecordTypeEntity(id: UUID) throws -> VitalRecordTypeEntity? {
        let request: NSFetchRequest<VitalRecordTypeEntity> = VitalRecordTypeEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }
    
    #if DEBUG
    /// Creates a fresh instance specifically for testing with an in-memory context.
    /// Do not use in production code; use `.shared` instead.
    static func createForTesting(context: NSManagedObjectContext) -> VitalWriteManager {
        return VitalWriteManager(context: context, privateStore: nil)
    }
    #endif
}
