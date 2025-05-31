import Foundation
import FirebaseFirestore
import FirebaseAuth

class PatientService: ObservableObject {
    @Published var onlineDoctors: [Doctor] = []
    @Published var appointments: [Appointment] = []
    private let db = Firestore.firestore()
    
    func fetchOnlineDoctors() async throws {
        let snapshot = try await db.collection("doutores")
            .whereField("isOnline", isEqualTo: true)
            .getDocuments()
        
        DispatchQueue.main.async {
            self.onlineDoctors = snapshot.documents.compactMap { document in
                let data = document.data()
                return Doctor(
                    id: document.documentID,
                    name: data["name"] as? String ?? "",
                    specialty: data["specialty"] as? String ?? "",
                    isOnline: data["isOnline"] as? Bool ?? false
                )
            }
        }
    }
    
    func fetchAppointments() async throws {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        
        let snapshot = try await db.collection("consultas")
            .whereField("patientId", isEqualTo: userId)
            .order(by: "date", descending: false)
            .getDocuments()
        
        DispatchQueue.main.async {
            self.appointments = snapshot.documents.compactMap { document in
                let data = document.data()
                let timestamp = data["date"] as? Timestamp
                let date = timestamp?.dateValue() ?? Date()
                
                return Appointment(
                    id: document.documentID,
                    doctorName: data["doctorName"] as? String ?? "",
                    date: date,
                    time: data["time"] as? String ?? "",
                    status: AppointmentStatus(rawValue: data["status"] as? String ?? "") ?? .scheduled
                )
            }
        }
    }
    
    func joinAppointment(appointmentId: String) async throws {
        // Implement video call joining logic here
        // This could involve generating a meeting link or token
    }
    
    func updateAppointmentStatus(appointmentId: String, status: AppointmentStatus) async throws {
        try await db.collection("consultas").document(appointmentId).updateData([
            "status": status.rawValue
        ])
    }
} 