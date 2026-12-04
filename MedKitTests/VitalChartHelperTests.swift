import Testing
import Foundation
@testable import MedKit

@Suite
struct VitalChartHelperTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    
    private func entry(daysAgo: Int, value: Double) -> VitalEntry {
        VitalEntry(
            date: calendar.date(byAdding: .day, value: -daysAgo, to: now)!,
            value1: value
        )
    }
    
    @Test
    func entriesInRange_filtersAndSortsOldestFirst() {
        let entries = [
            entry(daysAgo: 1, value: 1),
            entry(daysAgo: 20, value: 2),
            entry(daysAgo: 5, value: 3),
            entry(daysAgo: 400, value: 4)
        ]
        
        let week = VitalChartHelper.entries(entries, in: .week, relativeTo: now, calendar: calendar)
        #expect(week.map(\.value1) == [3, 1])
        
        let month = VitalChartHelper.entries(entries, in: .month, relativeTo: now, calendar: calendar)
        #expect(month.map(\.value1) == [2, 3, 1])
        
        let all = VitalChartHelper.entries(entries, in: .all, relativeTo: now, calendar: calendar)
        #expect(all.map(\.value1) == [4, 2, 3, 1])
    }
    
    @Test
    func nearestEntry_picksClosestDate() {
        let entries = [entry(daysAgo: 10, value: 1), entry(daysAgo: 2, value: 2)]
        let target = calendar.date(byAdding: .day, value: -3, to: now)!
        
        #expect(VitalChartHelper.nearestEntry(to: target, in: entries)?.value1 == 2)
        #expect(VitalChartHelper.nearestEntry(to: target, in: []) == nil)
    }
    
    @Test
    func statistics_computesAverageMinMax() {
        let statistics = VitalStatistics(values: [120, 130, 110])
        #expect(statistics?.average == 120)
        #expect(statistics?.minimum == 110)
        #expect(statistics?.maximum == 130)
        #expect(VitalStatistics(values: []) == nil)
    }
    
    @Test
    func formattedValue_includesSecondValueAndUnit() {
        let bloodPressure = VitalPreset.bloodPressure.makeRecordType()
        #expect(bloodPressure.formattedValue(of: VitalEntry(value1: 120, value2: 80)) == "120/80 mmHg")
        
        let custom = VitalRecordType(name: "Score", unit: "")
        #expect(custom.formattedValue(of: VitalEntry(value1: 7)) == "7")
    }
    
    @Test
    func chartSeries_splitsTwoValueTypes() {
        let bloodPressure = VitalPreset.bloodPressure.makeRecordType()
        let entries = [VitalEntry(value1: 120, value2: 80), VitalEntry(value1: 125, value2: 82)]
        
        let series = VitalChartView.series(for: bloodPressure, entries: entries)
        #expect(series.count == 2)
        #expect(series[0].points.map(\.value) == [120, 125])
        #expect(series[1].points.map(\.value) == [80, 82])
        
        let heartRate = VitalPreset.heartRate.makeRecordType()
        #expect(VitalChartView.series(for: heartRate, entries: [VitalEntry(value1: 70)]).count == 1)
    }
}
