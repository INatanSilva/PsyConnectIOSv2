import Foundation
import FirebaseFirestore
import FirebaseAuth

class NotesService: ObservableObject {
	private let db = Firestore.firestore()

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

	func save(note: PatientNote) async throws {
		try await db.collection("patientNotes").document(note.id).setData(note.toFirestoreData(), merge: true)
	}
}

