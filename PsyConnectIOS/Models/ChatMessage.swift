import Foundation
import FirebaseFirestore

struct ChatMessage: Identifiable, Hashable {
	let id: String
	let chatId: String
	let senderId: String
	let text: String
	let createdAt: Date

	init(id: String, chatId: String, senderId: String, text: String, createdAt: Date) {
		self.id = id
		self.chatId = chatId
		self.senderId = senderId
		self.text = text
		self.createdAt = createdAt
	}

	init?(document: QueryDocumentSnapshot, chatId: String) {
		let data = document.data()
		guard let senderId = data["senderId"] as? String,
				let text = data["text"] as? String,
				let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() else {
			return nil
		}
		self.id = document.documentID
		self.chatId = chatId
		self.senderId = senderId
		self.text = text
		self.createdAt = createdAt
	}
}

