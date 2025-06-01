import Foundation
import FirebaseFirestore

struct ConnectionRequest: Identifiable {
    let id: String
    let doctorId: String
    let doctorName: String
    let patientId: String
    let status: ConnectionStatus
    let createdAt: Date
    let type: String
    
    enum ConnectionStatus: String {
        case pending = "pending"
        case accepted = "accepted"
        case rejected = "rejected"
    }
    
    init(id: String, data: [String: Any]) {
        self.id = id
        self.doctorId = data["doctorId"] as? String ?? ""
        self.doctorName = data["doctorName"] as? String ?? ""
        self.patientId = data["patientId"] as? String ?? ""
        self.status = ConnectionStatus(rawValue: data["status"] as? String ?? "pending") ?? .pending
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
        self.type = data["type"] as? String ?? "connection_request"
    }
} 