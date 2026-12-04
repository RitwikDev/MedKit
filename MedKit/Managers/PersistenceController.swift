//
//  PersistenceController.swift
//  MedKit
//
//  Created by Rishik Dev on 19/06/26.
//

import CloudKit
import CoreData
import Foundation

/// A modular manager responsible for initialising and managing the Core Data stack
/// and its integration with CloudKit for both private and shared databases.
public final class PersistenceController {
    
    /// The shared singleton instance of the persistence controller.
    public static let shared = PersistenceController()
    
    /// The underlying CloudKit container managing the Core Data SQLite stores.
    public let container: NSPersistentCloudKitContainer
    
    /// The shared persistent store where accepted CloudKit shares are stored.
    public private(set) var sharedPersistentStore: NSPersistentStore?
    
    /// The private persistent store where the user's private data is stored.
    public private(set) var privatePersistentStore: NSPersistentStore?

    /// Observes CloudKit events to run the one-off orphaned document cleanup after a completed import.
    private var cloudKitEventObserver: NSObjectProtocol?

    /// Set once orphaned documents (left behind before `documents` cascaded on delete) have been removed on this device.
    private static let didRemoveOrphanedDocumentsKey = "didRemoveOrphanedDocuments"

    /// Helper property to safely retrieve the shared persistent store.
    public var sharedStore: NSPersistentStore? {
        if let store = sharedPersistentStore {
            return store
        }
        return container.persistentStoreCoordinator.persistentStores.first { store in
            store.url?.lastPathComponent.caseInsensitiveCompare("Shared.sqlite") == .orderedSame
        }
    }
    
    /// Initialises the Core Data stack and configures CloudKit sharing zones.
    /// - Parameter inMemory: If true, the database is stored in memory (useful for SwiftUI Previews and Unit Testing).
    private init(inMemory: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "MedKit")
        
        guard let defaultDescription = container.persistentStoreDescriptions.first else {
            fatalError("Failed to retrieve a persistent store description.")
        }
        
        if inMemory {
            defaultDescription.url = URL(fileURLWithPath: "/dev/null")
            defaultDescription.type = NSInMemoryStoreType
            defaultDescription.cloudKitContainerOptions = nil
            container.persistentStoreDescriptions = [defaultDescription]
        } else {
            let storesURL = defaultDescription.url!.deletingLastPathComponent()
            let containerIdentifier = "iCloud.com.rss.MedKit"
            
            // 1. Private Store Configuration
            let privateStoreURL = storesURL.appendingPathComponent("Private.sqlite")
            defaultDescription.url = privateStoreURL
            defaultDescription.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            defaultDescription.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            let privateOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: containerIdentifier)
            privateOptions.databaseScope = .private
            defaultDescription.cloudKitContainerOptions = privateOptions
            
            // 2. Shared Store Configuration
            guard let sharedDescription = defaultDescription.copy() as? NSPersistentStoreDescription else {
                fatalError("Copying the private store description returned an unexpected value.")
            }
            let sharedStoreURL = storesURL.appendingPathComponent("Shared.sqlite")
            sharedDescription.url = sharedStoreURL
            let sharedOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: containerIdentifier)
            sharedOptions.databaseScope = .shared
            sharedDescription.cloudKitContainerOptions = sharedOptions
            
            // Apply both configurations to the container
            container.persistentStoreDescriptions = [defaultDescription, sharedDescription]
        }
        
        // Load the persistent stores
        container.loadPersistentStores { storeDescription, error in
            if let error = error as NSError? {
                // In production, log to a telemetry service or display a critical error alert.
                fatalError("Unresolved error loading Core Data stores: \(error), \(error.userInfo)")
            }
        }
        
        if !inMemory {
            let storesURL = defaultDescription.url!.deletingLastPathComponent()
            let privateStoreURL = storesURL.appendingPathComponent("Private.sqlite")
            let sharedStoreURL = storesURL.appendingPathComponent("Shared.sqlite")
            
            let coordinator = container.persistentStoreCoordinator
            self.privatePersistentStore = coordinator.persistentStore(for: privateStoreURL)
            self.sharedPersistentStore = coordinator.persistentStore(for: sharedStoreURL)

            observeImportsForOrphanedDocumentCleanup()
        }

        // Ensure the context automatically merges changes synced remotely from iCloud
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

        removeMedicinesWithoutID()
    }

    // MARK: - Blank Medicine Cleanup

    /// Deletes medicines that have no `id`.
    ///
    /// An earlier `fetchById` inserted an empty medicine whenever a lookup found nothing, and the next save
    /// persisted (and synced) it. With no `id` these can't be opened or deleted from the UI, since the list
    /// gives them a new random ID on every fetch. `save()` always sets an `id`, so any medicine without one
    /// is such a leftover. Runs on every launch so blanks synced from devices on older builds are removed too.
    /// Only the private store is cleaned; records in the shared store belong to other users.
    func removeMedicinesWithoutID() {
        let context = container.viewContext
        context.performAndWait {
            let request: NSFetchRequest<MedicineEntity> = MedicineEntity.fetchRequest()
            request.predicate = NSPredicate(format: "id == nil")
            if let privateStore = privatePersistentStore {
                request.affectedStores = [privateStore]
            }

            do {
                let blanks = try context.fetch(request)
                guard !blanks.isEmpty else { return }
                blanks.forEach(context.delete)
                try context.save()
            } catch {
                // Leave them for the next launch rather than risk committing a partial change later.
                context.rollback()
            }
        }
    }

    // MARK: - Orphaned Document Cleanup

    /// Waits for a successful private-store import before cleaning up, because while an import is
    /// in progress a document can arrive before its relationship and look orphaned when it isn't.
    private func observeImportsForOrphanedDocumentCleanup() {
        guard !UserDefaults.standard.bool(forKey: Self.didRemoveOrphanedDocumentsKey) else { return }

        cloudKitEventObserver = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: container,
            queue: nil
        ) { [weak self] notification in
            guard let self,
                  let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event,
                  event.type == .import,
                  event.endDate != nil,
                  event.succeeded,
                  let privateStore = self.privatePersistentStore,
                  event.storeIdentifier == privateStore.identifier else { return }

            self.removeOrphanedDocuments(in: privateStore)
        }
    }

    /// Deletes documents in the private store that no longer belong to a custom field value.
    /// Documents in the shared store belong to other users, so they're never touched.
    private func removeOrphanedDocuments(in store: NSPersistentStore) {
        let context = container.newBackgroundContext()
        context.perform { [weak self] in
            guard let self, !UserDefaults.standard.bool(forKey: Self.didRemoveOrphanedDocumentsKey) else { return }

            let request: NSFetchRequest<DocumentEntity> = DocumentEntity.fetchRequest()
            request.predicate = NSPredicate(format: "customFieldValue == nil")
            request.affectedStores = [store]
            request.includesPropertyValues = false

            do {
                let orphans = try context.fetch(request)
                orphans.forEach(context.delete)
                if context.hasChanges {
                    try context.save()
                }

                UserDefaults.standard.set(true, forKey: Self.didRemoveOrphanedDocumentsKey)
                if let observer = self.cloudKitEventObserver {
                    NotificationCenter.default.removeObserver(observer)
                    self.cloudKitEventObserver = nil
                }
            } catch {
                // Leave the flag unset so the cleanup is retried after the next import.
                context.rollback()
            }
        }
    }
    
#if DEBUG
    /// Creates a fresh instance specifically for testing with an in-memory context.
    /// Do not use in production code; use `.shared` instead.
    public static func createForTesting(inMemory: Bool = true) -> PersistenceController {
        return PersistenceController(inMemory: inMemory)
    }
#endif
}
