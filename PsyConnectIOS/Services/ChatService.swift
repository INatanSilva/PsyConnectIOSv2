import Foundation
import FirebaseFirestore
import FirebaseAuth

class ChatService: ObservableObject {
    private let db = Firestore.firestore()
    private let notificationService = NotificationService.shared
    private var listeners: [String: ListenerRegistration] = [:]

    func chatId(doctorId: String, patientId: String) -> String {
        return [doctorId, patientId].sorted().joined(separator: "_")
    }

    func ensureChat(doctorId: String, patientId: String, appointmentId: String?, doctorName: String?, patientName: String?) async throws -> String {
        let id = chatId(doctorId: doctorId, patientId: patientId)
        let chatRef = db.collection("chats").document(id)
        let snapshot = try await chatRef.getDocument()
        if !snapshot.exists {
            var data: [String: Any] = [
                "participants": [
                    "doctorId": doctorId,
                    "patientId": patientId
                ],
                "createdAt": Timestamp(date: Date()),
                "lastMessageAt": Timestamp(date: Date(timeIntervalSince1970: 0))
            ]
            if let appointmentId = appointmentId { data["appointmentId"] = appointmentId }
            if let doctorName = doctorName { data["doctorName"] = doctorName }
            if let patientName = patientName { data["patientName"] = patientName }
            try await chatRef.setData(data)
        }
        return id
    }

    func sendMessage(chatId: String, text: String, senderId: String, senderName: String, senderType: String) async throws {
        let messageId = UUID().uuidString
        let createdAt = Date()
        
        // Criar documento da mensagem
        try await db.collection("chats").document(chatId).collection("messages").document(messageId).setData([
            "senderId": senderId,
            "text": text,
            "createdAt": Timestamp(date: createdAt)
        ])
        
        // Atualizar o último timestamp e mensagem do chat
        try await db.collection("chats").document(chatId).updateData([
            "lastMessage": text,
            "lastMessageAt": Timestamp(date: createdAt)
        ])
        
        // Obter informações do chat para enviar notificação
        let chatDoc = try await db.collection("chats").document(chatId).getDocument()
        if let chatData = chatDoc.data(),
           let participants = chatData["participants"] as? [String: String] {
            
            let patientId = participants["patientId"] ?? ""
            let doctorId = participants["doctorId"] ?? ""
            
            let preview = String(text.prefix(50)) + (text.count > 50 ? "..." : "")
            
            if senderType == "doctor", !patientId.isEmpty {
                notificationService.sendMessageNotification(
                    recipientId: patientId,
                    senderName: senderName,
                    chatId: chatId,
                    messagePreview: preview
                )
            } else if senderType == "patient", !doctorId.isEmpty {
                notificationService.sendMessageNotification(
                    recipientId: doctorId,
                    senderName: senderName,
                    chatId: chatId,
                    messagePreview: preview
                )
            }
        }
    }

    func observeMessages(chatId: String, onChange: @escaping ([ChatMessage]) -> Void) {
        listeners[chatId]?.remove()
        let listener = db.collection("chats").document(chatId)
            .collection("messages")
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    print("Chat observe error: \(error.localizedDescription)")
                    return
                }
                guard let documents = snapshot?.documents else {
                    onChange([])
                    return
                }
                let messages: [ChatMessage] = documents.compactMap { ChatMessage(document: $0, chatId: chatId) }
                onChange(messages)
            }
        listeners[chatId] = listener
    }

    func removeObserver(chatId: String) {
        listeners[chatId]?.remove()
        listeners.removeValue(forKey: chatId)
    }
}
