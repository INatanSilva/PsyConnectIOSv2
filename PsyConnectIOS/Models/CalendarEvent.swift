import Foundation
import FirebaseFirestore

struct CalendarEvent: Identifiable, Codable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let doctorId: String
    let patientId: String?
    let appointmentId: String?
    let type: EventType
    let status: EventStatus
    let createdAt: Date
    var updatedAt: Date
    
    enum EventType: String, Codable, CaseIterable {
        case appointment = "appointment"
        case breakTime = "break"
        case unavailable = "unavailable"
        case blocked = "blocked"
        
        var displayName: String {
            switch self {
            case .appointment: return "Consulta"
            case .breakTime: return "Intervalo"
            case .unavailable: return "Indisponível"
            case .blocked: return "Bloqueado"
            }
        }
        
        var color: String {
            switch self {
            case .appointment: return "#007AFF"
            case .breakTime: return "#FF9500"
            case .unavailable: return "#FF3B30"
            case .blocked: return "#8E8E93"
            }
        }
    }
    
    enum EventStatus: String, Codable, CaseIterable {
        case scheduled = "scheduled"
        case confirmed = "confirmed"
        case completed = "completed"
        case cancelled = "cancelled"
        case noShow = "no_show"
        
        var displayName: String {
            switch self {
            case .scheduled: return "Agendado"
            case .confirmed: return "Confirmado"
            case .completed: return "Concluído"
            case .cancelled: return "Cancelado"
            case .noShow: return "Faltou"
            }
        }
    }
    
    init(id: String = UUID().uuidString,
         title: String,
         startDate: Date,
         endDate: Date,
         doctorId: String,
         patientId: String? = nil,
         appointmentId: String? = nil,
         type: EventType = .appointment,
         status: EventStatus = .scheduled) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.doctorId = doctorId
        self.patientId = patientId
        self.appointmentId = appointmentId
        self.type = type
        self.status = status
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    var duration: TimeInterval {
        return endDate.timeIntervalSince(startDate)
    }
    
    var durationInMinutes: Int {
        return Int(duration / 60)
    }
    
    var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.timeZone = TimeZone(identifier: "Europe/Lisbon")
        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }
    
    var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.timeZone = TimeZone(identifier: "Europe/Lisbon")
        return formatter.string(from: startDate)
    }
    
    var shortDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.timeZone = TimeZone(identifier: "Europe/Lisbon")
        return formatter.string(from: startDate)
    }
    
    // Firestore conversion
    var dictionary: [String: Any] {
        var dict: [String: Any] = [
            "id": id,
            "title": title,
            "startDate": Timestamp(date: startDate),
            "endDate": Timestamp(date: endDate),
            "doctorId": doctorId,
            "type": type.rawValue,
            "status": status.rawValue,
            "createdAt": Timestamp(date: createdAt),
            "updatedAt": Timestamp(date: updatedAt)
        ]
        
        if let patientId = patientId {
            dict["patientId"] = patientId
        }
        
        if let appointmentId = appointmentId {
            dict["appointmentId"] = appointmentId
        }
        
        return dict
    }
    
    init?(from document: DocumentSnapshot) {
        guard let data = document.data(),
              let title = data["title"] as? String,
              let startDateTimestamp = data["startDate"] as? Timestamp,
              let endDateTimestamp = data["endDate"] as? Timestamp,
              let doctorId = data["doctorId"] as? String,
              let typeString = data["type"] as? String,
              let type = EventType(rawValue: typeString),
              let statusString = data["status"] as? String,
              let status = EventStatus(rawValue: statusString),
              let createdAtTimestamp = data["createdAt"] as? Timestamp,
              let updatedAtTimestamp = data["updatedAt"] as? Timestamp else {
            return nil
        }
        
        self.id = document.documentID
        self.title = title
        self.startDate = startDateTimestamp.dateValue()
        self.endDate = endDateTimestamp.dateValue()
        self.doctorId = doctorId
        self.patientId = data["patientId"] as? String
        self.appointmentId = data["appointmentId"] as? String
        self.type = type
        self.status = status
        self.createdAt = createdAtTimestamp.dateValue()
        self.updatedAt = updatedAtTimestamp.dateValue()
    }
}

// MARK: - CalendarEvent Extensions

extension CalendarEvent {
    func conflicts(with other: CalendarEvent) -> Bool {
        return startDate < other.endDate && endDate > other.startDate
    }
    
    func conflicts(with timeSlot: TimeSlot) -> Bool {
        return startDate < timeSlot.endTime && endDate > timeSlot.startTime
    }
    
    func isInPast() -> Bool {
        return endDate < Date()
    }
    
    func isToday() -> Bool {
        let calendar = Calendar.current
        return calendar.isDate(startDate, inSameDayAs: Date())
    }
    
    func isSameDay(as date: Date) -> Bool {
        let calendar = Calendar.current
        return calendar.isDate(startDate, inSameDayAs: date)
    }
    
    func canBeCancelled() -> Bool {
        let now = Date()
        let minimumCancellationTime: TimeInterval = 24 * 60 * 60 // 24 horas
        return startDate.timeIntervalSince(now) > minimumCancellationTime && 
               (status == .scheduled || status == .confirmed)
    }
    
    func canBeRescheduled() -> Bool {
        return canBeCancelled()
    }
}