import Foundation
import FirebaseFirestore

struct Appointment: Identifiable, Codable {
    let id: String
    let doctorId: String
    let doctorName: String
    let patientId: String
    let patientName: String
    var status: AppointmentStatus
    let scheduledDate: Date
    let scheduledTime: String
    var startTime: Date?
    var endTime: Date?
    let duration: Int // in minutes
    var notes: String?
    var paymentIntentId: String?
    var amountPaid: Int? // in cents
    var currency: String?
    let createdAt: Date
    var updatedAt: Date
    var cancelledAt: Date?
    var cancelledBy: String?
    var cancellationReason: String?
    var reminderSent: Bool
    var followUpRequired: Bool
    
    init(id: String = UUID().uuidString,
         doctorId: String,
         doctorName: String,
         patientId: String,
         patientName: String,
         status: AppointmentStatus = .pending,
         scheduledDate: Date,
         scheduledTime: String,
         startTime: Date? = nil,
         endTime: Date? = nil,
         duration: Int = 60,
         notes: String? = nil,
         paymentIntentId: String? = nil,
         amountPaid: Int? = nil,
         currency: String? = "EUR",
         reminderSent: Bool = false,
         followUpRequired: Bool = false) {
        self.id = id
        self.doctorId = doctorId
        self.doctorName = doctorName
        self.patientId = patientId
        self.patientName = patientName
        self.status = status
        self.scheduledDate = scheduledDate
        self.scheduledTime = scheduledTime
        self.startTime = startTime
        self.endTime = endTime
        self.duration = duration
        self.notes = notes
        self.paymentIntentId = paymentIntentId
        self.amountPaid = amountPaid
        self.currency = currency
        self.createdAt = Date()
        self.updatedAt = Date()
        self.reminderSent = reminderSent
        self.followUpRequired = followUpRequired
    }
    
    // Computed properties
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.locale = Locale(identifier: "pt_PT")
        return formatter.string(from: scheduledDate)
    }
    
    var formattedDateTime: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "pt_PT")
        
        // Combine date and time
        let dateTimeString = "\(formattedDate) às \(scheduledTime)"
        return dateTimeString
    }
    
    var formattedAmount: String {
        guard let amountPaid = amountPaid else { return "Valor não definido" }
        let euros = Double(amountPaid) / 100.0
        return String(format: "€%.2f", euros)
    }
    
    var isUpcoming: Bool {
        return scheduledDate > Date() && (status == .scheduled || status == .paid)
    }
    
    var isPast: Bool {
        return scheduledDate < Date()
    }
    
    var canBeCancelled: Bool {
        let cancellationDeadline = Calendar.current.date(byAdding: .hour, value: -24, to: scheduledDate) ?? scheduledDate
        return Date() < cancellationDeadline && (status == .scheduled || status == .paid)
    }
    
    var statusColor: String {
        switch status {
        case .pending: return "orange"
        case .paid: return "blue"
        case .scheduled: return "green"
        case .inProgress: return "purple"
        case .completed: return "gray"
        case .cancelled: return "red"
        case .noShow: return "red"
        }
    }
    
    // Firestore conversion
    var dictionary: [String: Any] {
        var dict: [String: Any] = [
            "id": id,
            "doctorId": doctorId,
            "doctorName": doctorName,
            "patientId": patientId,
            "patientName": patientName,
            "status": status.rawValue,
            "scheduledDate": Timestamp(date: scheduledDate),
            "scheduledTime": scheduledTime,
            "duration": duration,
            "createdAt": Timestamp(date: createdAt),
            "updatedAt": Timestamp(date: updatedAt),
            "reminderSent": reminderSent,
            "followUpRequired": followUpRequired
        ]
        
        if let startTime = startTime { dict["startTime"] = Timestamp(date: startTime) }
        if let endTime = endTime { dict["endTime"] = Timestamp(date: endTime) }
        if let notes = notes { dict["notes"] = notes }
        if let paymentIntentId = paymentIntentId { dict["paymentIntentId"] = paymentIntentId }
        if let amountPaid = amountPaid { dict["amountPaid"] = amountPaid }
        if let currency = currency { dict["currency"] = currency }
        if let cancelledAt = cancelledAt { dict["cancelledAt"] = Timestamp(date: cancelledAt) }
        if let cancelledBy = cancelledBy { dict["cancelledBy"] = cancelledBy }
        if let cancellationReason = cancellationReason { dict["cancellationReason"] = cancellationReason }
        
        return dict
    }
    
    init?(from document: DocumentSnapshot) {
        guard let data = document.data(),
              let doctorId = data["doctorId"] as? String,
              let doctorName = data["doctorName"] as? String,
              let patientId = data["patientId"] as? String,
              let patientName = data["patientName"] as? String,
              let statusString = data["status"] as? String,
              let status = AppointmentStatus(rawValue: statusString),
              let scheduledDateTimestamp = data["scheduledDate"] as? Timestamp,
              let scheduledTime = data["scheduledTime"] as? String,
              let duration = data["duration"] as? Int,
              let createdAtTimestamp = data["createdAt"] as? Timestamp,
              let updatedAtTimestamp = data["updatedAt"] as? Timestamp else {
            return nil
        }
        
        self.id = document.documentID
        self.doctorId = doctorId
        self.doctorName = doctorName
        self.patientId = patientId
        self.patientName = patientName
        self.status = status
        self.scheduledDate = scheduledDateTimestamp.dateValue()
        self.scheduledTime = scheduledTime
        self.duration = duration
        self.createdAt = createdAtTimestamp.dateValue()
        self.updatedAt = updatedAtTimestamp.dateValue()
        
        // Optional fields
        self.startTime = (data["startTime"] as? Timestamp)?.dateValue()
        self.endTime = (data["endTime"] as? Timestamp)?.dateValue()
        self.notes = data["notes"] as? String
        self.paymentIntentId = data["paymentIntentId"] as? String
        self.amountPaid = data["amountPaid"] as? Int
        self.currency = data["currency"] as? String
        self.cancelledAt = (data["cancelledAt"] as? Timestamp)?.dateValue()
        self.cancelledBy = data["cancelledBy"] as? String
        self.cancellationReason = data["cancellationReason"] as? String
        self.reminderSent = data["reminderSent"] as? Bool ?? false
        self.followUpRequired = data["followUpRequired"] as? Bool ?? false
    }
}

enum AppointmentStatus: String, CaseIterable, Codable {
    case pending = "Aguardando Confirmação"
    case paid = "Pago"
    case scheduled = "Agendada"
    case inProgress = "Em Andamento"
    case completed = "Concluída"
    case cancelled = "Cancelada"
    case noShow = "Faltou"
    
    var displayName: String {
        return self.rawValue
    }
    
    var systemImageName: String {
        switch self {
        case .pending: return "clock.badge.questionmark"
        case .paid: return "creditcard.fill"
        case .scheduled: return "calendar.badge.checkmark"
        case .inProgress: return "video.fill"
        case .completed: return "checkmark.circle.fill"
        case .cancelled: return "xmark.circle.fill"
        case .noShow: return "person.badge.minus"
        }
    }
}

// MARK: - Appointment Extensions

extension Appointment {
    mutating func updateStatus(_ newStatus: AppointmentStatus, by userId: String? = nil, reason: String? = nil) {
        self.status = newStatus
        self.updatedAt = Date()
        
        if newStatus == .cancelled {
            self.cancelledAt = Date()
            self.cancelledBy = userId
            self.cancellationReason = reason
        }
    }
    
    mutating func markAsStarted() {
        self.status = .inProgress
        self.startTime = Date()
        self.updatedAt = Date()
    }
    
    mutating func markAsCompleted(notes: String? = nil) {
        self.status = .completed
        self.endTime = Date()
        self.notes = notes
        self.updatedAt = Date()
    }
    
    mutating func addNotes(_ notes: String) {
        if let existingNotes = self.notes {
            self.notes = existingNotes + "\n\n" + notes
        } else {
            self.notes = notes
        }
        self.updatedAt = Date()
    }
    
    func shouldSendReminder() -> Bool {
        guard !reminderSent else { return false }
        
        let reminderTime = Calendar.current.date(byAdding: .hour, value: -24, to: scheduledDate) ?? scheduledDate
        return Date() >= reminderTime && isUpcoming
    }
    
    static func filterByStatus(_ appointments: [Appointment], status: AppointmentStatus) -> [Appointment] {
        return appointments.filter { $0.status == status }
    }
    
    static func filterUpcoming(_ appointments: [Appointment]) -> [Appointment] {
        return appointments.filter { $0.isUpcoming }
    }
    
    static func filterPast(_ appointments: [Appointment]) -> [Appointment] {
        return appointments.filter { $0.isPast }
    }
    
    static func sortByDate(_ appointments: [Appointment], ascending: Bool = true) -> [Appointment] {
        return appointments.sorted { first, second in
            if ascending {
                return first.scheduledDate < second.scheduledDate
            } else {
                return first.scheduledDate > second.scheduledDate
            }
        }
    }
}