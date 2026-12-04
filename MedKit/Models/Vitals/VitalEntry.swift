//
//  VitalEntry.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

/// A single recorded measurement, e.g. 120/80 mmHg at a given date-time.
struct VitalEntry: Identifiable, Hashable {
    var id: UUID = UUID()
    var date: Date = .now
    var value1: Double = 0
    /// Only set for record types with two values (e.g. diastolic blood pressure).
    var value2: Double? = nil
    var note: String = ""
}
