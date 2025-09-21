import Foundation
import Combine
import FirebaseAuth

@MainActor
class ChatViewModel: ObservableObject {
	@Published var messages: [ChatMessage] = []
	@Published var inputText: String = ""
	@Published var isSending: Bool = false

	let chatService = ChatService()
	let chatId: String
	let doctorId: String
	let patientId: String

	init(doctorId: String, patientId: String, appointmentId: String?, doctorName: String?, patientName: String?) {
		self.doctorId = doctorId
		self.patientId = patientId
		self.chatId = chatService.chatId(doctorId: doctorId, patientId: patientId)

		Task {
			try? await chatService.ensureChat(doctorId: doctorId, patientId: patientId, appointmentId: appointmentId, doctorName: doctorName, patientName: patientName)
			chatService.observeMessages(chatId: chatId) { [weak self] newMessages in
				Task { @MainActor in
					self?.messages = newMessages
				}
			}
		}
	}

	deinit {
		chatService.removeObserver(chatId: chatId)
	}

	func send() {
		let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !text.isEmpty else { return }
		isSending = true
		Task {
			do {
				try await chatService.sendMessage(chatId: chatId, text: text)
				await MainActor.run { self.inputText = "" }
			} catch {
				print("Erro ao enviar mensagem: \(error.localizedDescription)")
			}
			await MainActor.run { self.isSending = false }
		}
	}

	func isMine(_ message: ChatMessage) -> Bool {
		return message.senderId == Auth.auth().currentUser?.uid
	}
}

