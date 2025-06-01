import Foundation
import FirebaseFirestore
import FirebaseAuth

class DoctorService: ObservableObject {
    @Published var connectionRequests: [ConnectionRequest] = []
    private let db = Firestore.firestore()
    
    func fetchConnectionRequests() async throws {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        let snapshot = try await db.collection("connection_requests")
            .whereField("doctorId", isEqualTo: doctorId)
            .whereField("status", isEqualTo: "pending")
            .order(by: "createdAt", descending: true)
            .getDocuments()
        
        await MainActor.run {
            self.connectionRequests = snapshot.documents.map { document in
                ConnectionRequest(id: document.documentID, data: document.data())
            }
        }
    }
    
    func handleConnectionRequest(_ request: ConnectionRequest, accept: Bool) async throws {
        let status = accept ? "accepted" : "rejected"
        
        try await db.collection("connection_requests")
            .document(request.id)
            .updateData([
                "status": status
            ])
        
        if accept {
            // Create an appointment or start the scheduling process
            let appointmentData: [String: Any] = [
                "doctorId": request.doctorId,
                "doctorName": request.doctorName,
                "patientId": request.patientId,
                "status": "pending_scheduling",
                "createdAt": Timestamp(date: Date()),
                "requestId": request.id
            ]
            
            try await db.collection("appointments").addDocument(data: appointmentData)
        }
        
        // Refresh the requests list
        try await fetchConnectionRequests()
    }
} 