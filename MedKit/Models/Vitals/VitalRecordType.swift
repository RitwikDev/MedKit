//
//  VitalRecordType.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

/// A kind of vital the user tracks (e.g. Blood Pressure), along with its recorded entries.
struct VitalRecordType: Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var unit: String = ""
    /// Either 1 or 2. Two-value types (e.g. blood pressure) record `value2` on every entry.
    var valueCount: Int = 1
    var primaryLabel: String = ""
    var secondaryLabel: String = ""
    /// The `VitalPreset` this type was created from, or nil for custom types.
    var presetKey: String? = nil
    var createdDate: Date = .now
    /// Sorted newest first.
    var entries: [VitalEntry] = []
    
    var preset: VitalPreset? {
        presetKey.flatMap(VitalPreset.init(rawValue:))
    }
    
    /// Presets define their own value count (e.g. blood pressure always has systolic and diastolic).
    var hasSecondaryValue: Bool {
        (preset?.valueCount ?? valueCount) > 1
    }
    
    /// Presets use their localized name so they follow the current app language.
    var displayName: String {
        preset?.localizedName ?? name
    }
    
    var displayPrimaryLabel: String {
        preset?.primaryLabel ?? (primaryLabel.trimmedIsEmpty ? String(localized: "Value") : primaryLabel)
    }
    
    var displaySecondaryLabel: String {
        preset?.secondaryLabel ?? (secondaryLabel.trimmedIsEmpty ? String(localized: "Second Value") : secondaryLabel)
    }
    
    var systemImage: String {
        preset?.systemImage ?? "waveform.path.ecg"
    }
    
    var latestEntry: VitalEntry? {
        entries.max { $0.date < $1.date }
    }
    
    /// Formats an entry's value(s) with the unit, e.g. "120/80 mmHg" or "72 bpm".
    func formattedValue(of entry: VitalEntry) -> String {
        var text = Self.format(entry.value1)
        if hasSecondaryValue, let value2 = entry.value2 {
            text += "/" + Self.format(value2)
        }
        return unit.trimmedIsEmpty ? text : "\(text) \(unit)"
    }
    
    static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
