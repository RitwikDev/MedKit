//
//  SettingsChartRecordsListView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

struct SettingsChartRecordsListView: View {
    @Environment(VitalsViewModel.self) private var vitalsViewModel
    
    var body: some View {
        List {
            ForEach(vitalsViewModel.recordTypes) { recordType in
                // The trailing number is how many entries the record has.
                LabeledContent(recordType.displayName, value: recordType.entries.count, format: .number)
            }
            .onDelete(perform: vitalsViewModel.deleteRecordTypes)
        }
        .navigationTitle("All Chart Records")
    }
}

#Preview {
    NavigationStack {
        SettingsChartRecordsListView()
    }
    .environment(VitalsViewModel())
}
