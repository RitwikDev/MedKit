//
//  VitalRecordTypeRowView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

struct VitalRecordTypeRowView: View {
    @Environment(\.colorScheme) private var colorScheme
    let recordType: VitalRecordType
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: recordType.systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(recordType.displayName)
                    .font(.headline)
                
                if let latestEntry = recordType.latestEntry {
                    Text(recordType.formattedValue(of: latestEntry))
                        .font(.subheadline)
                    Text(latestEntry.date, format: .dateTime.day().month().year().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    EmptyEntryView(text: "No entries")
                        .font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .roundedRectBackground(
            colour: colorScheme == .dark ?
            Color(uiColor: .systemGray4) :
                Color(uiColor: .systemBackground)
        )
        .shadow(
            color: colorScheme == .dark ? .black :
                    .gray,
            radius: 10
        )
        .padding(.vertical, 5)
    }
}

#Preview {
    VitalRecordTypeRowView(
        recordType: .init(
            id: UUID(),
            name: "Blood Glucose",
            unit: "mg/dL",
            valueCount: 1,
            primaryLabel: "Value",
            secondaryLabel: "",
            presetKey: "bloodGlucose",
            createdDate: .now,
            entries: [.init(value1: 80)]
        )
    )
}
