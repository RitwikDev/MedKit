//
//  MedicineStockEndDateCalculator.swift
//  MedKit
//
//  Created by Ritwik Dev on 03/08/26.
//

import Foundation

class MedicineStockEndDateCalculator
{
    public static func calculate(
        stock: StockModel?,
        dosage: DosageModel?,
        startingFrom baseDate: Date? = nil
    ) -> Date? {
        guard let stock = stock,
              stock.quantity >= 0,
              let dosage = dosage,
              let dosageQuantity = dosage.dosageQuantity,
              dosageQuantity > 0,
              !dosage.reminderTimes.isEmpty else {
            return nil
        }
        
        let actualBaseDate = baseDate ?? max(Date(), dosage.startDate ?? Date())
        guard let nextDosageDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: actualBaseDate) else {
            return nil
        }
        
        let calendar = Calendar.current
        let dailyUsage = dosageQuantity * Float(dosage.reminderTimes.count)
        let fullDaysCovered = Int(floor(stock.quantity / dailyUsage))
        
        // If they don't even have enough for the first dose, stockout is immediately on nextDosageDate
        if fullDaysCovered == 0 {
            return nextDosageDate
        }
        
        // At this point, fullDaysCovered >= 1, so they can take at least 1 dose.
        let jumpsRequired = fullDaysCovered - 1
        var rawStockEndDate = nextDosageDate
        
        switch dosage.repeatType {
        case .daily:
            rawStockEndDate = calendar.date(byAdding: .day, value: jumpsRequired, to: nextDosageDate) ?? nextDosageDate
        case .never:
            // Since fullDaysCovered >= 1, they have enough for this single dose.
            return nil
            
        case .selectDays:
            var currentDate = nextDosageDate
            var remaining = jumpsRequired
            while remaining > 0 {
                currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
                let weekday = calendar.component(.weekday, from: currentDate)
                if let day = Day(weekdayNumber: weekday), dosage.selectedDays.contains(day) {
                    remaining -= 1
                }
            }
            rawStockEndDate = currentDate
            
        case .alternateDays:
            rawStockEndDate = calendar.date(byAdding: .day, value: jumpsRequired * 2, to: nextDosageDate) ?? nextDosageDate
            
        case .fortnightly:
            rawStockEndDate = calendar.date(byAdding: .day, value: jumpsRequired * 14, to: nextDosageDate) ?? nextDosageDate
            
        case .monthly, .quarterly, .biannually, .annually:
            // Step through the actual dose dates: adding months to an already clamped date
            // (e.g. 28 Feb from a 31 Jan start) would drift away from the start day.
            var currentDate = nextDosageDate
            for _ in 0..<jumpsRequired {
                guard let dayAfter = calendar.date(byAdding: .day, value: 1, to: currentDate),
                      let followingDose = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: dayAfter) else {
                    // The schedule ends before the stock runs out.
                    return nil
                }
                currentDate = followingDose
            }
            rawStockEndDate = currentDate

        case .custom:
            let futureDates = dosage.selectedDates.compactMap { calendar.date(from: $0) }
                .map { calendar.startOfDay(for: $0) }
                .filter { $0 >= nextDosageDate }
                .sorted()
            
            // If the total scheduled future dates <= fullDaysCovered, they don't run out.
            if futureDates.count > fullDaysCovered {
                rawStockEndDate = futureDates[jumpsRequired] // futureDates[fullDaysCovered - 1]
            } else {
                return nil
            }
        }
        
        if let dosageEndDate = dosage.endDate {
            let normalizedDosageEndDate = calendar.startOfDay(for: dosageEndDate)
            if rawStockEndDate > normalizedDosageEndDate {
                return nil
            }
        }
        
        return rawStockEndDate
    }
}
