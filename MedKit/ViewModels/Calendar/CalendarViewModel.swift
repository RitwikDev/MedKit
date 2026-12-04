//
//  CalendarViewModel.swift
//  MedKit
//
//  Created by Ritwik Dev on 13/07/26.
//

import SwiftUI
import Observation

@Observable
@MainActor
class CalendarViewModel {
    var currentMonth: Date = Date() {
        didSet {
            updateSelectedDateToFirstOfMonth()
            triggerEventGeneration()
        }
    }
    
    public func daysForMonth(of date: Date) -> [CalendarDay] {
        CalendarUIHelper.generateDays(for: date)
    }
    
    public func monthYearHeaderString(for date: Date) -> String {
        CalendarUIHelper.monthYearHeader(for: date)
    }
    
    var currentRecordName: String = "You"
    var selectedDate: Date = Date()
    var events: [Date: [CalendarEvent]] = [:]
    var medicines: [CalendarMedicine] = []
    var errorMessage: String? = nil
    
    private let calendar = Calendar.current
    
    private let globalDataManager: GlobalDataManagerProtocol
    private let calendarMedicineReadManager: CalendarMedicineReadManagerProtocol
    private let medicineReadManager: MedicineReadManagerProtocol
    private let medicineWriteManager: MedicineWriteManagerProtocol
    private let scheduleService: any ScheduleGenerationServiceProtocol
    
    private var eventGenerationTask: Task<Void, Never>?
    
    init(globalDataManager: GlobalDataManagerProtocol = GlobalDataManager.shared,
         calendarMedicineReadManager: CalendarMedicineReadManagerProtocol = CalendarMedicineReadManager.shared,
         medicineReadManager: MedicineReadManagerProtocol = MedicineReadManager.shared,
         medicineWriteManager: MedicineWriteManagerProtocol = MedicineWriteManager.shared,
         scheduleService: any ScheduleGenerationServiceProtocol = ScheduleGenerationService()) {
        self.globalDataManager = globalDataManager
        self.calendarMedicineReadManager = calendarMedicineReadManager
        self.medicineReadManager = medicineReadManager
        self.medicineWriteManager = medicineWriteManager
        self.scheduleService = scheduleService
    }
    
    private func fetchRecordName() {
        Task {
            let name = await globalDataManager.fetchCurrentRecordName() ?? "You"
            await MainActor.run {
                self.currentRecordName = name
                self.triggerEventGeneration()
            }
        }
    }
    
    public func initialiseMedicines() {
        fetchRecordName()
        reloadMedicines()
    }

    /// Reloads medicines and regenerates events without re-fetching the CloudKit user identity,
    /// so it's cheap enough to call on every data change.
    public func reloadMedicines() {
        do {
            try medicines = calendarMedicineReadManager.getMedicines()
            triggerEventGeneration()
        } catch {
            errorMessage = AppError.calendarLoadFailed.errorDescription
            medicines = []
        }
    }
    
    public func changeMonth(by value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: currentMonth) {
            currentMonth = newMonth
        }
    }
    
    public func getEvents(forDate date: Date) -> [CalendarEvent] {
        let dateKey = calendar.startOfDay(for: date)
        let dayEvents = events[dateKey] ?? []
        
        return dayEvents.sorted { $0.date < $1.date }
    }
    
    // MARK: - Private Helpers
    
    private func updateSelectedDateToFirstOfMonth() {
        if let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth)) {
            selectedDate = firstOfMonth
        }
    }
    
    private func triggerEventGeneration() {
        let targetMonth = currentMonth
        let currentMedicines = medicines
        
        eventGenerationTask?.cancel()
        
        eventGenerationTask = Task {
            // Await the actor's heavy calculation in the background
            let newEvents = await scheduleService.generateEvents(for: targetMonth, medicines: currentMedicines, currentRecordName: self.currentRecordName)
            
            // Allow cancellation check
            guard !Task.isCancelled else { return }
            
            // Assign the result back on the Main thread
            await MainActor.run {
                if self.currentMonth == targetMonth {
                    self.events = newEvents
                }
            }
        }
    }
    
    public func toggleDoseLog(for event: CalendarEvent) {
        guard event.eventType == .dosage, let medicineID = event.medicineID else { return }
        let isTaken = !event.isTaken
        let date = event.date
        
        Task {
            do {
                let localID = self.currentRecordName
                let medicine = try medicineReadManager.fetchById(medicineID)
                var updatedLogs = medicine.doseLogs
                
                if let idx = updatedLogs.firstIndex(where: { 
                    Calendar.current.isDate($0.date, equalTo: date, toGranularity: .minute) &&
                    ($0.takenByUserName == localID || $0.takenByUserName == "You" || localID == "You")
                }) {
                    if isTaken {
                        updatedLogs[idx].isTaken = true
                        updatedLogs[idx].takenByUserName = localID
                    } else {
                        updatedLogs.remove(at: idx)
                    }
                } else if isTaken {
                    updatedLogs.append(DoseLogModel(date: date, isTaken: true, takenByUserName: localID))
                }
                
                var mutableMedicine = medicine
                mutableMedicine.doseLogs = updatedLogs
                
                try medicineWriteManager.save(mutableMedicine)
                
                await MainActor.run {
                    self.initialiseMedicines() // Reload data and regenerate events
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = AppError.doseRecordUpdateFailed.errorDescription
                }
            }
        }
    }
}
