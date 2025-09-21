import Foundation
import FirebaseFirestore
import FirebaseAuth

class ChatService: ObservableObject {
	private let db = Firestore.firestore()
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
				"participants": ["doctorId": doctorId, "patientId": patientId],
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

	func sendMessage(chatId: String, text: String) async throws {
		guard let currentUserId = Auth.auth().currentUser?.uid else { return }
		let messagesRef = db.collection("chats").document(chatId).collection("messages")
		let messageData: [String: Any] = [
			"senderId": currentUserId,
			"text": text,
			"createdAt": Timestamp(date: Date())
		]
		_ = try await messagesRef.addDocument(data: messageData)
		try await db.collection("chats").document(chatId).updateData([
			"lastMessage": text,
			"lastMessageAt": Timestamp(date: Date())
		])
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

