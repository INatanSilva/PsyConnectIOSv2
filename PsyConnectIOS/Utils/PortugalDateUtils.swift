import Foundation

struct PortugalDateUtils {
    
    // MARK: - Constants
    
    static let portugalTimeZone = TimeZone(identifier: "Europe/Lisbon")!
    static let portugalLocale = Locale(identifier: "pt_PT")
    
    // MARK: - Calendar
    
    static var portugalCalendar: Calendar {
        var calendar = Calendar.current
        calendar.timeZone = portugalTimeZone
        calendar.locale = portugalLocale
        return calendar
    }
    
    // MARK: - Date Formatters
    
    static var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var fullDateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var dateTimeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var dayOfWeekFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var shortDayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var monthYearFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var hourMinuteFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    static var dayMonthFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd/MM"
        formatter.locale = portugalLocale
        formatter.timeZone = portugalTimeZone
        return formatter
    }
    
    // MARK: - Date Utilities
    
    static func now() -> Date {
        return Date()
    }
    
    static func today() -> Date {
        return portugalCalendar.startOfDay(for: Date())
    }
    
    static func tomorrow() -> Date {
        return portugalCalendar.date(byAdding: .day, value: 1, to: today())!
    }
    
    static func startOfWeek(for date: Date = Date()) -> Date {
        let calendar = portugalCalendar
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: components)!
    }
    
    static func endOfWeek(for date: Date = Date()) -> Date {
        let startOfWeek = self.startOfWeek(for: date)
        return portugalCalendar.date(byAdding: .day, value: 6, to: startOfWeek)!
    }
    
    static func startOfMonth(for date: Date = Date()) -> Date {
        let components = portugalCalendar.dateComponents([.year, .month], from: date)
        return portugalCalendar.date(from: components)!
    }
    
    static func endOfMonth(for date: Date = Date()) -> Date {
        let startOfMonth = self.startOfMonth(for: date)
        return portugalCalendar.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!
    }
    
    static func daysInMonth(for date: Date = Date()) -> Int {
        return portugalCalendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }
    
    static func weekday(for date: Date) -> Int {
        return portugalCalendar.component(.weekday, from: date)
    }
    
    static func isWeekend(_ date: Date) -> Bool {
        let weekday = self.weekday(for: date)
        return weekday == 1 || weekday == 7 // Domingo ou Sábado
    }
    
    static func isToday(_ date: Date) -> Bool {
        return portugalCalendar.isDate(date, inSameDayAs: Date())
    }
    
    static func isTomorrow(_ date: Date) -> Bool {
        return portugalCalendar.isDate(date, inSameDayAs: tomorrow())
    }
    
    static func isInPast(_ date: Date) -> Bool {
        return date < Date()
    }
    
    static func isSameDay(_ date1: Date, _ date2: Date) -> Bool {
        return portugalCalendar.isDate(date1, inSameDayAs: date2)
    }
    
    static func daysBetween(_ startDate: Date, _ endDate: Date) -> Int {
        let components = portugalCalendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    // MARK: - Time Utilities
    
    static func createTime(hour: Int, minute: Int, for date: Date = Date()) -> Date? {
        var components = portugalCalendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return portugalCalendar.date(from: components)
    }
    
    static func addMinutes(_ minutes: Int, to date: Date) -> Date {
        return portugalCalendar.date(byAdding: .minute, value: minutes, to: date) ?? date
    }
    
    static func addHours(_ hours: Int, to date: Date) -> Date {
        return portugalCalendar.date(byAdding: .hour, value: hours, to: date) ?? date
    }
    
    static func addDays(_ days: Int, to date: Date) -> Date {
        return portugalCalendar.date(byAdding: .day, value: days, to: date) ?? date
    }
    
    static func minutesBetween(_ startDate: Date, _ endDate: Date) -> Int {
        let components = portugalCalendar.dateComponents([.minute], from: startDate, to: endDate)
        return components.minute ?? 0
    }
    
    // MARK: - Business Hours
    
    static func isBusinessHours(_ date: Date) -> Bool {
        let hour = portugalCalendar.component(.hour, from: date)
        let weekday = self.weekday(for: date)
        
        // Segunda a Sexta, 8h às 18h
        return weekday >= 2 && weekday <= 6 && hour >= 8 && hour < 18
    }
    
    static func nextBusinessDay(from date: Date = Date()) -> Date {
        var nextDay = addDays(1, to: date)
        while isWeekend(nextDay) {
            nextDay = addDays(1, to: nextDay)
        }
        return nextDay
    }
    
    // MARK: - Formatting Helpers
    
    static func formatTime(_ date: Date) -> String {
        return timeFormatter.string(from: date)
    }
    
    static func formatDate(_ date: Date) -> String {
        return dateFormatter.string(from: date)
    }
    
    static func formatDateTime(_ date: Date) -> String {
        return dateTimeFormatter.string(from: date)
    }
    
    static func formatDayOfWeek(_ date: Date) -> String {
        return dayOfWeekFormatter.string(from: date)
    }
    
    static func formatShortDay(_ date: Date) -> String {
        return shortDayFormatter.string(from: date)
    }
    
    static func formatMonthYear(_ date: Date) -> String {
        return monthYearFormatter.string(from: date)
    }
    
    static func formatTimeRange(_ startDate: Date, _ endDate: Date) -> String {
        return "\(formatTime(startDate)) - \(formatTime(endDate))"
    }
    
    // MARK: - Relative Date Formatting
    
    static func relativeString(for date: Date) -> String {
        if isToday(date) {
            return "Hoje"
        } else if isTomorrow(date) {
            return "Amanhã"
        } else if daysBetween(Date(), date) == -1 {
            return "Ontem"
        } else {
            return formatDate(date)
        }
    }
    
    // MARK: - Working Days
    
    static func workingDaysInRange(from startDate: Date, to endDate: Date) -> [Date] {
        var workingDays: [Date] = []
        var currentDate = startDate
        
        while currentDate <= endDate {
            if !isWeekend(currentDate) {
                workingDays.append(currentDate)
            }
            currentDate = addDays(1, to: currentDate)
        }
        
        return workingDays
    }
    
    static func nextWorkingDays(count: Int, from date: Date = Date()) -> [Date] {
        var workingDays: [Date] = []
        var currentDate = date
        
        while workingDays.count < count {
            if !isWeekend(currentDate) {
                workingDays.append(currentDate)
            }
            currentDate = addDays(1, to: currentDate)
        }
        
        return workingDays
    }
}

// MARK: - Date Extensions

extension Date {
    var portugalTime: Date {
        let timeZone = TimeZone(identifier: "Europe/Lisbon")!
        let offset = timeZone.secondsFromGMT(for: self)
        return addingTimeInterval(TimeInterval(offset))
    }
    
    func toPortugalTimeZone() -> Date {
        return self.portugalTime
    }
    
    func formatPortugalTime() -> String {
        return PortugalDateUtils.formatTime(self)
    }
    
    func formatPortugalDate() -> String {
        return PortugalDateUtils.formatDate(self)
    }
    
    func formatPortugalDateTime() -> String {
        return PortugalDateUtils.formatDateTime(self)
    }
}