import Foundation
import FirebaseFirestore
import FirebaseAuth

class NotesService: ObservableObject {
	private let db = Firestore.firestore()
	private let notificationService = NotificationService.shared

	func loadOrCreateNote(doctorId: String, patientId: String) async throws -> PatientNote {
		let noteId = "\(doctorId)_\(patientId)"
		let ref = db.collection("patientNotes").document(noteId)
		let snapshot = try await ref.getDocument()
		if let note = PatientNote(document: snapshot) { return note }
		let new = PatientNote(
			id: noteId,
			doctorId: doctorId,
			patientId: patientId,
			updatedAt: Date(),
			shareWithPatient: false
		)
		try await ref.setData(new.toFirestoreData())
		return new
	}

	/// Loads a note by its document ID. Throws if not found or mapping fails.
	func loadNoteById(noteId: String) async throws -> PatientNote {
		let ref = db.collection("patientNotes").document(noteId)
		let snapshot = try await ref.getDocument()
		guard let note = PatientNote(document: snapshot) else {
			throw NSError(domain: "NotesService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Anotação não encontrada"])
		}
		return note
	}

	/// Loads the shared note for a patient-doctor pair without creating a new one.
	/// Ensures `shareWithPatient == true`. Throws if none found.
	func loadSharedNoteForPatient(doctorId: String, patientId: String) async throws -> PatientNote {
		let query = db.collection("patientNotes")
			.whereField("doctorId", isEqualTo: doctorId)
			.whereField("patientId", isEqualTo: patientId)
			.whereField("shareWithPatient", isEqualTo: true)
			.limit(to: 1)
		let snapshot = try await query.getDocuments()
		guard let doc = snapshot.documents.first, let note = PatientNote(document: doc) else {
			throw NSError(domain: "NotesService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Anotações não compartilhadas ou inexistentes"])
		}
		return note
	}

	func save(note: PatientNote) async throws {
		let oldNote = try await loadOrCreateNote(doctorId: note.doctorId, patientId: note.patientId)
		let wasShared = oldNote.shareWithPatient
		
		try await db.collection("patientNotes").document(note.id).setData(note.toFirestoreData(), merge: true)
		
		// Se a nota foi compartilhada agora e não estava compartilhada antes
		if note.shareWithPatient && !wasShared {
			// Buscar nome do médico para a notificação
			let doctorDoc = try await db.collection("doutores").document(note.doctorId).getDocument()
			if let doctorData = doctorDoc.data(), let doctorName = doctorData["name"] as? String {
				// Enviar notificação para o paciente
				notificationService.sendNoteNotification(
					patientId: note.patientId,
					doctorName: doctorName,
					noteId: note.id
				)
			}
		}
	}
}

