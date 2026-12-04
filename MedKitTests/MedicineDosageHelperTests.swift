import Testing
import Foundation
@testable import MedKit

@Suite
struct MedicineDosageHelperTests {
    
    @Test
    func getNextDosageDate_neverRepeat_beforeStart() {
        let calendar = Calendar.current
        let today = Date()
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        let dosage = DosageModel(id: UUID(), dosageQuantity: 1.0, startDate: tomorrow, endDate: nil, reminderTimes: [], repeatType: .never, selectedDays: [], selectedDates: [])
        
        // If we ask for the next dosage starting from today, it should be tomorrow
        let nextDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: today)
        #expect(calendar.isDate(nextDate!, inSameDayAs: tomorrow))
    }
    
    @Test
    func getNextDosageDate_neverRepeat_afterStart() {
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let dosage = DosageModel(id: UUID(), dosageQuantity: 1.0, startDate: yesterday, endDate: nil, reminderTimes: [], repeatType: .never, selectedDays: [])
        
        let nextDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: today)
        #expect(nextDate == nil)
    }

    @Test
    func getNextDosageDate_alternateDays_schedule() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        let dayAfterTomorrow = calendar.date(byAdding: .day, value: 2, to: today)!
        let threeDaysLater = calendar.date(byAdding: .day, value: 3, to: today)!
        let fourDaysLater = calendar.date(byAdding: .day, value: 4, to: today)!
        
        let dosage = DosageModel(
            id: UUID(),
            dosageQuantity: 1.0,
            startDate: today,
            endDate: fourDaysLater,
            reminderTimes: [],
            repeatType: .alternateDays
        )
        
        // 1. On startDate: next dose is today
        let dateOnStart = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: today)
        #expect(calendar.isDate(dateOnStart!, inSameDayAs: today))
        
        // 2. On day 1 (off-day): next dose is day 2
        let dateBetweenDoses = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: tomorrow)
        #expect(calendar.isDate(dateBetweenDoses!, inSameDayAs: dayAfterTomorrow))
        
        // 3. On day 2 (on-day): next dose is day 2
        let dateOnSecondDose = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: dayAfterTomorrow)
        #expect(calendar.isDate(dateOnSecondDose!, inSameDayAs: dayAfterTomorrow))
        
        // 4. On day 3 (off-day): next dose is day 4
        let dateOnThirdDay = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: threeDaysLater)
        #expect(calendar.isDate(dateOnThirdDay!, inSameDayAs: fourDaysLater))
        
        // 5. Past end date (day 5): returns nil
        let fiveDaysLater = calendar.date(byAdding: .day, value: 5, to: today)!
        let datePastEnd = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: fiveDaysLater)
        #expect(datePastEnd == nil)
    }

    @Test
    func getNextDosageDate_selectDays() {
        let calendar = Calendar.current
        let today = Date()
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: today)!
        // Use a date we know the weekday of, but let's just use current components
        let weekday = calendar.component(.weekday, from: today)
        let dayEnum = Day(weekdayNumber: weekday)!
        
        // Set up dosage matching today's weekday
        let dosage = DosageModel(id: UUID(), dosageQuantity: 1.0, startDate: today, endDate: nextWeek, reminderTimes: [], repeatType: .selectDays, selectedDays: [dayEnum], selectedDates: [])
        
        let nextDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: today)
        #expect(calendar.isDate(nextDate!, inSameDayAs: today))
    }
    
    @Test
    func getNextDosageDate_withEndDatePassed() {
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let lastWeek = calendar.date(byAdding: .day, value: -7, to: today)!
        
        // Fortnightly schedule that already ended
        let dosage = DosageModel(id: UUID(), dosageQuantity: 1.0, startDate: lastWeek, endDate: yesterday, reminderTimes: [], repeatType: .fortnightly, selectedDays: [], selectedDates: [])
        
        let nextDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: today)
        #expect(nextDate == nil)
    }

    @Test(arguments: [
        (RepeatType.monthly, 2027, 3, 1, 2027, 3, 31),
        (RepeatType.monthly, 2027, 3, 15, 2027, 3, 31),
        (RepeatType.monthly, 2027, 5, 1, 2027, 5, 31),
        (RepeatType.monthly, 2027, 2, 15, 2027, 2, 28),
        (RepeatType.quarterly, 2027, 5, 1, 2027, 7, 31),
        (RepeatType.biannually, 2027, 8, 1, 2028, 1, 31)
    ])
    func getNextDosageDate_endOfMonthStartDoesNotDrift(
        repeatType: RepeatType,
        baseYear: Int, baseMonth: Int, baseDay: Int,
        expectedYear: Int, expectedMonth: Int, expectedDay: Int
    ) {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 31))!
        let base = calendar.date(from: DateComponents(year: baseYear, month: baseMonth, day: baseDay))!
        let expected = calendar.date(from: DateComponents(year: expectedYear, month: expectedMonth, day: expectedDay))!

        let dosage = DosageModel(startDate: start, repeatType: repeatType)

        let nextDate = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: base)
        #expect(nextDate == expected)
    }

    @Test
    func stockEndDate_monthlyEndOfMonthStartDoesNotDrift() {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 31))!
        let base = calendar.date(from: DateComponents(year: 2027, month: 2, day: 1))!
        let expected = calendar.date(from: DateComponents(year: 2027, month: 3, day: 31))!

        let dosage = DosageModel(dosageQuantity: 1, startDate: start, reminderTimes: [ReminderTime(time: start)], repeatType: .monthly)
        // Enough for two doses: 28 Feb and 31 Mar.
        let stock = StockModel(id: UUID(), quantity: 2, unit: "tablets", endDate: .distantFuture)

        let endDate = MedicineStockEndDateCalculator.calculate(stock: stock, dosage: dosage, startingFrom: base)
        #expect(endDate == expected)
    }
}
