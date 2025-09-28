import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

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
			do {
				try await chatService.ensureChat(doctorId: doctorId, patientId: patientId, appointmentId: appointmentId, doctorName: doctorName, patientName: patientName)
			} catch {
				print("Erro ao garantir chat: \(error.localizedDescription)")
			}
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
				// Determinar se o remetente é médico ou paciente
				let currentUserId = Auth.auth().currentUser?.uid ?? ""
				let isDoctor = currentUserId == doctorId
				let senderType = isDoctor ? "doctor" : "patient"
				
				// Obter nome do usuário atual
				let senderName = await getUserName(userId: currentUserId, isDoctor: isDoctor)
				
				try await chatService.sendMessage(
					chatId: chatId, 
					text: text, 
					senderId: currentUserId, 
					senderName: senderName, 
					senderType: senderType
				)
				await MainActor.run { self.inputText = "" }
			} catch {
				print("Erro ao enviar mensagem: \(error.localizedDescription)")
			}
			await MainActor.run { self.isSending = false }
		}
	}
	
	// Função auxiliar para obter o nome do usuário
	private func getUserName(userId: String, isDoctor: Bool) async -> String {
		do {
			let collection = isDoctor ? "doutores" : "pacientes"
			let db = Firestore.firestore()
			let userDoc = try await db.collection(collection).document(userId).getDocument()
			return userDoc.data()?["name"] as? String ?? "Usuário"
		} catch {
			print("Erro ao buscar nome do usuário: \(error.localizedDescription)")
			return "Usuário"
		}
	}

	func isMine(_ message: ChatMessage) -> Bool {
		return message.senderId == Auth.auth().currentUser?.uid
	}
}

