import Foundation

@MainActor
class PatientNoteViewModel: ObservableObject {
	@Published var note: PatientNote?
	@Published var isLoading = false
	@Published var errorMessage: String?

	private let notesService = NotesService()
	let doctorId: String
	let patientId: String

	init(doctorId: String, patientId: String) {
		self.doctorId = doctorId
		self.patientId = patientId
	}

	func load() async {
		isLoading = true
		do {
			let loaded = try await notesService.loadOrCreateNote(doctorId: doctorId, patientId: patientId)
			self.note = loaded
			isLoading = false
		} catch {
			self.errorMessage = error.localizedDescription
			isLoading = false
		}
	}

	func save() async {
		guard let note = note else { return }
		var updated = note
		updated.updatedAt = Date()
		do { try await notesService.save(note: updated); self.note = updated } catch { self.errorMessage = error.localizedDescription }
	}
}

