//
//  VitalsViewModel.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// Changes are applied to `recordTypes` first (animated) and then persisted, so lists update in a
/// single smooth step. If persisting fails, the list is reloaded from the store to undo the change.
@Observable
@MainActor
class VitalsViewModel {
    var recordTypes: [VitalRecordType] = []
    var errorMessage: String? = nil
    
    // Injectable dependencies
    private let readManager: VitalReadManagerProtocol
    private let writeManager: VitalWriteManagerProtocol
    
    init(
        readManager: VitalReadManagerProtocol = VitalReadManager.shared,
        writeManager: VitalWriteManagerProtocol = VitalWriteManager.shared
    ) {
        self.readManager = readManager
        self.writeManager = writeManager
        fetchAllRecordTypes()
        
        Task { [weak self] in
            // Refresh whenever CloudKit imports changes from the user's other devices.
            // This also fires after our own saves, which `fetchAllRecordTypes` ignores as nothing changed.
            for await _ in NotificationCenter.default.notifications(named: .NSPersistentStoreRemoteChange) {
                await MainActor.run {
                    self?.fetchAllRecordTypes()
                }
            }
        }
    }
    
    func fetchAllRecordTypes() {
        do {
            let fetched = try readManager.fetchAllRecordTypes()
            // Only assign real changes, so views aren't invalidated by reloads that match what's shown.
            if fetched != recordTypes {
                withAnimation {
                    recordTypes = fetched
                }
            }
        } catch {
            errorMessage = AppError.databaseFetchFailed.errorDescription
        }
    }
    
    func recordType(withId id: UUID) -> VitalRecordType? {
        recordTypes.first { $0.id == id }
    }
    
    /// Whether a record type with the same name, or created from the same preset, already exists.
    func recordTypeExists(name: String, presetKey: String? = nil) -> Bool {
        recordTypes.contains { recordType in
            if let presetKey, recordType.presetKey == presetKey { return true }
            return recordType.displayName.trimmedLocalizedCaseInsensitiveEquals(name)
        }
    }
    
    // MARK: - Record Types
    
    func addRecordType(_ recordType: VitalRecordType) {
        withAnimation {
            recordTypes.append(recordType)
        }
        
        do {
            try writeManager.saveRecordType(recordType)
        } catch {
            errorMessage = AppError.vitalSaveFailed.errorDescription
            fetchAllRecordTypes()
        }
    }
    
    /// Deletes a record type along with all its entries.
    func deleteRecordType(id: UUID) {
        withAnimation {
            recordTypes.removeAll { $0.id == id }
        }
        
        do {
            try writeManager.deleteRecordType(id: id)
        } catch {
            errorMessage = AppError.vitalDeleteFailed.errorDescription
            fetchAllRecordTypes()
        }
    }
    
    /// - Parameter offsets: The index set from a SwiftUI `onDelete` modifier.
    func deleteRecordTypes(at offsets: IndexSet) {
        offsets.map { recordTypes[$0].id }.forEach(deleteRecordType(id:))
    }
    
    /// Deletes every record type along with all their entries.
    func deleteAllRecordTypes() {
        withAnimation {
            recordTypes.removeAll()
        }
        
        do {
            try writeManager.deleteAllRecordTypes()
        } catch {
            errorMessage = AppError.vitalDeleteFailed.errorDescription
            fetchAllRecordTypes()
        }
    }
    
    // MARK: - Entries
    
    /// Inserts a new entry or updates an existing one with the same id.
    func saveEntry(_ entry: VitalEntry, to recordTypeID: UUID) {
        if let index = recordTypes.firstIndex(where: { $0.id == recordTypeID }) {
            withAnimation {
                var entries = recordTypes[index].entries
                entries.removeAll { $0.id == entry.id }
                entries.append(entry)
                // Keep newest first, matching what the read manager returns.
                recordTypes[index].entries = entries.sorted { $0.date > $1.date }
            }
        }
        
        do {
            try writeManager.saveEntry(entry, to: recordTypeID)
        } catch AppError.vitalNotFound {
            errorMessage = AppError.vitalNotFound.errorDescription
            fetchAllRecordTypes()
        } catch {
            errorMessage = AppError.vitalSaveFailed.errorDescription
            fetchAllRecordTypes()
        }
    }
    
    func deleteEntry(id: UUID, from recordTypeID: UUID) {
        if let index = recordTypes.firstIndex(where: { $0.id == recordTypeID }) {
            withAnimation {
                recordTypes[index].entries.removeAll { $0.id == id }
            }
        }
        
        do {
            try writeManager.deleteEntry(id: id)
        } catch {
            errorMessage = AppError.vitalDeleteFailed.errorDescription
            fetchAllRecordTypes()
        }
    }
}
