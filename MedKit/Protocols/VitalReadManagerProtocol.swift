//
//  VitalReadManagerProtocol.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

protocol VitalReadManagerProtocol {
    func fetchAllRecordTypes() throws -> [VitalRecordType]
    func fetchRecordType(id: UUID) throws -> VitalRecordType
}
