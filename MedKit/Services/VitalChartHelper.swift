//
//  VitalChartHelper.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import Foundation

/// The time window shown in a vital chart.
enum VitalChartRange: String, CaseIterable, Identifiable {
    case week
    case month
    case threeMonths
    case year
    case all
    
    var id: Self { self }
    
    /// Short labels, since they're shown in a segmented picker.
    var localizedName: String {
        switch self {
        case .week: String(localized: "W", comment: "Chart range: one week")
        case .month: String(localized: "M", comment: "Chart range: one month")
        case .threeMonths: String(localized: "3M", comment: "Chart range: three months")
        case .year: String(localized: "Y", comment: "Chart range: one year")
        case .all: String(localized: "All", comment: "Chart range: all entries")
        }
    }
    
    /// The earliest date included in this range, or nil for `.all`.
    func startDate(relativeTo now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .week: calendar.date(byAdding: .day, value: -7, to: now)
        case .month: calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }
}

/// Summary statistics for a set of values.
struct VitalStatistics: Equatable {
    let average: Double
    let minimum: Double
    let maximum: Double
    
    /// Returns nil when there are no values.
    init?(values: [Double]) {
        guard let minimum = values.min(), let maximum = values.max() else { return nil }
        self.average = values.reduce(0, +) / Double(values.count)
        self.minimum = minimum
        self.maximum = maximum
    }
}

enum VitalChartHelper {
    /// Returns the entries within the range, sorted oldest first for plotting.
    static func entries(
        _ entries: [VitalEntry],
        in range: VitalChartRange,
        relativeTo now: Date = .now,
        calendar: Calendar = .current
    ) -> [VitalEntry] {
        let startDate = range.startDate(relativeTo: now, calendar: calendar)
        return entries
            .filter { entry in
                guard let startDate else { return true }
                return entry.date >= startDate
            }
            .sorted { $0.date < $1.date }
    }
    
    /// Returns the entry closest in time to the given date, used for chart selection.
    static func nearestEntry(to date: Date, in entries: [VitalEntry]) -> VitalEntry? {
        entries.min {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        }
    }
}
