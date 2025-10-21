import Foundation
import FirebaseFirestore

struct DoctorAvailability: Identifiable, Codable {
    let id: String
    let doctorId: String
    let dayOfWeek: Int // 1 = Sunday, 2 = Monday, etc.
    let startTime: String // "09:00"
    let endTime: String // "17:00"
    var isActive: Bool
    let consultationDuration: Int // em minutos
    let breakBetweenConsultations: Int // em minutos
    let createdAt: Date
    var updatedAt: Date
    
    init(id: String = UUID().uuidString, 
         doctorId: String, 
         dayOfWeek: Int, 
         startTime: String, 
         endTime: String, 
         isActive: Bool = true,
         consultationDuration: Int = 60,
         breakBetweenConsultations: Int = 15) {
        self.id = id
        self.doctorId = doctorId
        self.dayOfWeek = dayOfWeek
        self.startTime = startTime
        self.endTime = endTime
        self.isActive = isActive
        self.consultationDuration = consultationDuration
        self.breakBetweenConsultations = breakBetweenConsultations
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    var dayName: String {
        let days = ["", "Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"]
        return days[dayOfWeek]
    }
    
    var timeRange: String {
        return "\(startTime) - \(endTime)"
    }
    
    // Firestore conversion
    var dictionary: [String: Any] {
        return [
            "id": id,
            "doctorId": doctorId,
            "dayOfWeek": dayOfWeek,
            "startTime": startTime,
            "endTime": endTime,
            "isActive": isActive,
            "consultationDuration": consultationDuration,
            "breakBetweenConsultations": breakBetweenConsultations,
            "createdAt": Timestamp(date: createdAt),
            "updatedAt": Timestamp(date: updatedAt)
        ]
    }
    
    init?(from document: DocumentSnapshot) {
        guard let data = document.data(),
              let doctorId = data["doctorId"] as? String,
              let dayOfWeek = data["dayOfWeek"] as? Int,
              let startTime = data["startTime"] as? String,
              let endTime = data["endTime"] as? String,
              let isActive = data["isActive"] as? Bool,
              let consultationDuration = data["consultationDuration"] as? Int,
              let breakBetweenConsultations = data["breakBetweenConsultations"] as? Int,
              let createdAtTimestamp = data["createdAt"] as? Timestamp,
              let updatedAtTimestamp = data["updatedAt"] as? Timestamp else {
            return nil
        }
        
        self.id = document.documentID
        self.doctorId = doctorId
        self.dayOfWeek = dayOfWeek
        self.startTime = startTime
        self.endTime = endTime
        self.isActive = isActive
        self.consultationDuration = consultationDuration
        self.breakBetweenConsultations = breakBetweenConsultations
        self.createdAt = createdAtTimestamp.dateValue()
        self.updatedAt = updatedAtTimestamp.dateValue()
    }
}

// MARK: - DoctorAvailability Extensions

extension DoctorAvailability {
    func generateTimeSlots(for date: Date) -> [TimeSlot] {
        let calendar = PortugalDateUtils.portugalCalendar
        
        guard isActive,
              calendar.component(.weekday, from: date) == dayOfWeek else {
            return []
        }
        
        let dateFormatter = PortugalDateUtils.hourMinuteFormatter
        
        guard let startDate = dateFormatter.date(from: startTime),
              let endDate = dateFormatter.date(from: endTime) else {
            return []
        }
        
        let startComponents = calendar.dateComponents([.hour, .minute], from: startDate)
        let endComponents = calendar.dateComponents([.hour, .minute], from: endDate)
        
        guard let dayStart = calendar.date(bySettingHour: startComponents.hour ?? 0,
                                          minute: startComponents.minute ?? 0,
                                          second: 0,
                                          of: date),
              let dayEnd = calendar.date(bySettingHour: endComponents.hour ?? 0,
                                        minute: endComponents.minute ?? 0,
                                        second: 0,
                                        of: date) else {
            return []
        }
        
        var timeSlots: [TimeSlot] = []
        var currentTime = dayStart
        
        while currentTime < dayEnd {
            let slotEnd = calendar.date(byAdding: .minute, value: consultationDuration, to: currentTime) ?? currentTime
            
            if slotEnd <= dayEnd {
                let timeSlot = TimeSlot(
                    startTime: currentTime,
                    endTime: slotEnd,
                    doctorId: doctorId
                )
                timeSlots.append(timeSlot)
            }
            
            // Adiciona o tempo da consulta + intervalo
            currentTime = calendar.date(byAdding: .minute, 
                                      value: consultationDuration + breakBetweenConsultations, 
                                      to: currentTime) ?? currentTime
        }
        
        return timeSlots
    }
}