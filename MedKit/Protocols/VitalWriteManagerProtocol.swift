//
//  VitalWriteManagerProtocol.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

protocol VitalWriteManagerProtocol {
    /// Inserts or updates a record type's own attributes. Its entries are saved separately.
    func saveRecordType(_ recordType: VitalRecordType) throws
    func deleteRecordType(id: UUID) throws
    /// Deletes every record type along with all their entries.
    func deleteAllRecordTypes() throws
    /// Inserts or updates an entry belonging to the given record type.
    func saveEntry(_ entry: VitalEntry, to recordTypeID: UUID) throws
    func deleteEntry(id: UUID) throws
}
