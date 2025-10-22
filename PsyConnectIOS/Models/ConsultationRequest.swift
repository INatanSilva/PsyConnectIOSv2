import Foundation
import FirebaseFirestore

// Legacy model for backward compatibility
struct ConsultationRequest: Identifiable {
    let id: String
    let patientId: String
    let patientName: String
    let createdAt: Date
    let status: String
    let type: String
    let date: Date?
    let time: String?
    
    // Convert to new Appointment model
    func toAppointment(doctorId: String, doctorName: String) -> PsyConnectIOS.Appointment {
        let appointmentStatus: PsyConnectIOS.AppointmentStatus
        switch status {
        case "Aguardando Confirmação":
            appointmentStatus = .pending
        case "Pago":
            appointmentStatus = .paid
        case "Agendada":
            appointmentStatus = .scheduled
        case "Concluída":
            appointmentStatus = .completed
        case "Cancelada":
            appointmentStatus = .cancelled
        default:
            appointmentStatus = .pending
        }
        
        return PsyConnectIOS.Appointment(
            id: id,
            doctorId: doctorId,
            doctorName: doctorName,
            patientId: patientId,
            patientName: patientName,
            status: appointmentStatus,
            scheduledDate: date ?? createdAt,
            scheduledTime: time ?? "A definir",
            duration: 60
        )
    }
}

// Extension to convert from Appointment to ConsultationRequest for legacy support
extension PsyConnectIOS.Appointment {
    func toConsultationRequest() -> ConsultationRequest {
        return ConsultationRequest(
            id: id,
            patientId: patientId,
            patientName: patientName,
            createdAt: createdAt,
            status: status.rawValue,
            type: "appointment",
            date: scheduledDate,
            time: scheduledTime
        )
    }
}