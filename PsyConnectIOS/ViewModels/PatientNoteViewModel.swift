import Foundation

@MainActor
class PatientNoteViewModel: ObservableObject {
	@Published var note: PatientNote?
	@Published var isLoading = false
	@Published var errorMessage: String?

	private let notesService = NotesService()
	let doctorId: String
	let patientId: String
	let readOnlySharedForPatient: Bool

	init(doctorId: String, patientId: String, readOnlySharedForPatient: Bool = false) {
		self.doctorId = doctorId
		self.patientId = patientId
		self.readOnlySharedForPatient = readOnlySharedForPatient
	}

	func load() async {
		isLoading = true
		do {
			let loaded: PatientNote
			if readOnlySharedForPatient {
				loaded = try await notesService.loadSharedNoteForPatient(doctorId: doctorId, patientId: patientId)
			} else {
				loaded = try await notesService.loadOrCreateNote(doctorId: doctorId, patientId: patientId)
			}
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

