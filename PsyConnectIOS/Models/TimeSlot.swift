import Foundation
import FirebaseFirestore

struct TimeSlot: Identifiable, Codable, Hashable {
    let id: String
    let startTime: Date
    let endTime: Date
    let isAvailable: Bool
    let doctorId: String
    var appointmentId: String?
    
    init(id: String = UUID().uuidString, startTime: Date, endTime: Date, isAvailable: Bool = true, doctorId: String, appointmentId: String? = nil) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.isAvailable = isAvailable
        self.doctorId = doctorId
        self.appointmentId = appointmentId
    }
    
    var duration: TimeInterval {
        return endTime.timeIntervalSince(startTime)
    }
    
    var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.timeZone = TimeZone(identifier: "Europe/Lisbon")
        return "\(formatter.string(from: startTime)) - \(formatter.string(from: endTime))"
    }
    
    var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.timeZone = TimeZone(identifier: "Europe/Lisbon")
        return formatter.string(from: startTime)
    }
    
    // Firestore conversion
    var dictionary: [String: Any] {
        var dict: [String: Any] = [
            "id": id,
            "startTime": Timestamp(date: startTime),
            "endTime": Timestamp(date: endTime),
            "isAvailable": isAvailable,
            "doctorId": doctorId
        ]
        
        if let appointmentId = appointmentId {
            dict["appointmentId"] = appointmentId
        }
        
        return dict
    }
    
    init?(from document: DocumentSnapshot) {
        guard let data = document.data(),
              let startTimeTimestamp = data["startTime"] as? Timestamp,
              let endTimeTimestamp = data["endTime"] as? Timestamp,
              let isAvailable = data["isAvailable"] as? Bool,
              let doctorId = data["doctorId"] as? String else {
            return nil
        }
        
        self.id = document.documentID
        self.startTime = startTimeTimestamp.dateValue()
        self.endTime = endTimeTimestamp.dateValue()
        self.isAvailable = isAvailable
        self.doctorId = doctorId
        self.appointmentId = data["appointmentId"] as? String
    }
}

// MARK: - TimeSlot Extensions

extension TimeSlot {
    func conflicts(with other: TimeSlot) -> Bool {
        return startTime < other.endTime && endTime > other.startTime
    }
    
    func isInPast() -> Bool {
        return endTime < Date()
    }
    
    func isToday() -> Bool {
        return Calendar.current.isDate(startTime, inSameDayAs: Date())
    }
    
    func isSameDay(as date: Date) -> Bool {
        return Calendar.current.isDate(startTime, inSameDayAs: date)
    }
}