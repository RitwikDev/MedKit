//
//  VitalPreset.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

/// Built-in record types offered as templates when adding a new record type.
///
/// Presets are never seeded automatically: doing so on every device would create
/// duplicates once the private store syncs through CloudKit.
/// The raw value is persisted in `VitalRecordTypeEntity.presetKey`, so never rename existing cases.
enum VitalPreset: String, CaseIterable, Identifiable {
    case bloodPressure
    case bloodGlucose
    case heartRate
    case weight
    case temperature
    case oxygenSaturation
    
    var id: Self { self }
    
    var localizedName: String {
        switch self {
        case .bloodPressure: String(localized: "Blood Pressure")
        case .bloodGlucose: String(localized: "Blood Glucose")
        case .heartRate: String(localized: "Heart Rate")
        case .weight: String(localized: "Weight")
        case .temperature: String(localized: "Body Temperature")
        case .oxygenSaturation: String(localized: "Oxygen Saturation")
        }
    }
    
    var defaultUnit: String {
        switch self {
        case .bloodPressure: "mmHg"
        case .bloodGlucose: "mg/dL"
        case .heartRate: "bpm"
        case .weight: "kg"
        case .temperature: "°C"
        case .oxygenSaturation: "%"
        }
    }
    
    var valueCount: Int {
        self == .bloodPressure ? 2 : 1
    }
    
    var primaryLabel: String {
        switch self {
        case .bloodPressure: String(localized: "Systolic")
        default: String(localized: "Value")
        }
    }
    
    var secondaryLabel: String {
        self == .bloodPressure ? String(localized: "Diastolic") : ""
    }
    
    var systemImage: String {
        switch self {
        case .bloodPressure: "heart.text.square"
        case .bloodGlucose: "drop"
        case .heartRate: "heart"
        case .weight: "scalemass"
        case .temperature: "thermometer.medium"
        case .oxygenSaturation: "lungs"
        }
    }
    
    /// Builds a new record type from this preset.
    /// - Parameter unit: Overrides the default unit (e.g. lb instead of kg).
    func makeRecordType(unit: String? = nil) -> VitalRecordType {
        VitalRecordType(
            name: localizedName,
            unit: unit ?? defaultUnit,
            valueCount: valueCount,
            primaryLabel: primaryLabel,
            secondaryLabel: secondaryLabel,
            presetKey: rawValue
        )
    }
}
