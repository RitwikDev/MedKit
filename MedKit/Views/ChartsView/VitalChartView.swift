//
//  VitalChartView.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Charts
import SwiftUI

/// Plots a record type's entries over time, with range selection and summary statistics.
struct VitalChartView: View {
    @Environment(VitalsViewModel.self) private var viewModel
    
    let recordTypeId: UUID
    
    @State private var range: VitalChartRange = .month
    @State private var selectedDate: Date? = nil
    
    private var recordType: VitalRecordType? {
        viewModel.recordType(withId: recordTypeId)
    }
    
    var body: some View {
        Group {
            if let recordType {
                content(for: recordType)
            } else {
                ContentUnavailableView("Record Not Found", systemImage: "exclamationmark.magnifyingglass")
            }
        }
        .navigationTitle(recordType?.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func content(for recordType: VitalRecordType) -> some View {
        let entries = VitalChartHelper.entries(recordType.entries, in: range)
        let series = Self.series(for: recordType, entries: entries)
        let selectedEntry = selectedDate.flatMap { VitalChartHelper.nearestEntry(to: $0, in: entries) }
        
        return List {
            Section {
                Picker("Range", selection: $range) {
                    ForEach(VitalChartRange.allCases) { range in
                        Text(range.localizedName).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .listRowSeparator(.hidden)
                
                if entries.isEmpty {
                    ContentUnavailableView(
                        "No Entries",
                        systemImage: "chart.xyaxis.line",
                        description: Text("There are no entries in this period.")
                    )
                    .frame(height: 300)
                } else {
                    chart(for: recordType, series: series, selectedEntry: selectedEntry)
                        .frame(height: 300)
                        .padding(.vertical, 8)
                }
            }
            
            ForEach(series) { series in
                if let statistics = VitalStatistics(values: series.points.map(\.value)) {
                    Section(recordType.hasSecondaryValue ? series.label : String(localized: "Summary")) {
                        statisticRow("Average", value: statistics.average, unit: recordType.unit)
                        statisticRow("Lowest", value: statistics.minimum, unit: recordType.unit)
                        statisticRow("Highest", value: statistics.maximum, unit: recordType.unit)
                    }
                }
            }
        }
        .onChange(of: range) {
            selectedDate = nil
        }
    }
    
    private func chart(
        for recordType: VitalRecordType,
        series: [VitalChartSeries],
        selectedEntry: VitalEntry?
    ) -> some View {
        Chart {
            ForEach(series) { series in
                ForEach(series.points) { point in
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Value", point.value)
                    )
                    .foregroundStyle(by: .value("Series", series.label))
                    .symbol(by: .value("Series", series.label))
                    .interpolationMethod(.monotone)
                    .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year().hour().minute()))
                    .accessibilityValue("\(series.label): \(VitalRecordType.format(point.value)) \(recordType.unit)")
                }
            }
            
            if let selectedEntry {
                RuleMark(x: .value("Selected", selectedEntry.date))
                    .foregroundStyle(.secondary.opacity(0.4))
                    .annotation(
                        position: .top,
                        spacing: 4,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        selectionCallout(for: recordType, entry: selectedEntry)
                    }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartLegend(recordType.hasSecondaryValue ? .visible : .hidden)
        .chartXSelection(value: $selectedDate)
    }
    
    private func selectionCallout(for recordType: VitalRecordType, entry: VitalEntry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.date, format: .dateTime.day().month().hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(recordType.formattedValue(of: entry))
                .font(.headline)
        }
        .padding(8)
        .background(.regularMaterial, in: .rect(cornerRadius: 8))
    }
    
    private func statisticRow(_ title: LocalizedStringKey, value: Double, unit: String) -> some View {
        LabeledContent(title) {
            Text(unit.trimmedIsEmpty ? VitalRecordType.format(value) : "\(VitalRecordType.format(value)) \(unit)")
        }
    }
    
    /// Splits entries into one series per value (e.g. Systolic and Diastolic).
    static func series(for recordType: VitalRecordType, entries: [VitalEntry]) -> [VitalChartSeries] {
        var result = [
            VitalChartSeries(
                id: 0,
                label: recordType.displayPrimaryLabel,
                points: entries.map { VitalChartPoint(id: $0.id, date: $0.date, value: $0.value1) }
            )
        ]
        
        if recordType.hasSecondaryValue {
            result.append(
                VitalChartSeries(
                    id: 1,
                    label: recordType.displaySecondaryLabel,
                    points: entries.compactMap { entry in
                        entry.value2.map { VitalChartPoint(id: entry.id, date: entry.date, value: $0) }
                    }
                )
            )
        }
        
        return result
    }
}

struct VitalChartSeries: Identifiable {
    /// 0 for the first value, 1 for the second. Labels aren't used since custom types may repeat them.
    let id: Int
    let label: String
    let points: [VitalChartPoint]
}

struct VitalChartPoint: Identifiable {
    let id: UUID
    let date: Date
    let value: Double
}

#Preview {
    NavigationStack {
        VitalChartView(recordTypeId: UUID())
    }
    .environment(VitalsViewModel())
}
