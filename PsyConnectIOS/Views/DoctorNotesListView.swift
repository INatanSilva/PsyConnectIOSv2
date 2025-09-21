import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct DoctorNotesListView: View {
    @State private var notes: [PatientNote] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var patientNames: [String: String] = [:]
    
    var body: some View {
        List {
            if isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else if notes.isEmpty {
                ContentUnavailableView("Sem anotações", systemImage: "note.text", description: Text("Crie anotações a partir da tela de Pacientes."))
            } else {
                ForEach(notes) { note in
                    NavigationLink(destination: PatientNoteView(doctorId: note.doctorId, patientId: note.patientId, patientName: patientNames[note.patientId] ?? maskedName(for: note.patientId))) {
                        HStack(spacing: 12) {
                            Image(systemName: "person.circle")
                                .font(.title3)
                                .foregroundColor(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(patientNames[note.patientId] ?? maskedName(for: note.patientId))
                                    .font(.headline)
                                Text("Atualizado em \(note.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if note.shareWithPatient {
                                Image(systemName: "person.fill.checkmark")
                                    .foregroundColor(.green)
                            }
                        }
                    }
                    .task { await ensurePatientNameLoaded(note.patientId) }
                }
            }
        }
        .navigationTitle("Anotações")
        .task { await loadNotes() }
        .refreshable { await loadNotes() }
        .alert("Erro", isPresented: .constant(errorMessage != nil)) { Button("OK") { errorMessage = nil } } message: { Text(errorMessage ?? "") }
    }
    
    private func loadNotes() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        isLoading = true
        defer { isLoading = false }
        let db = Firestore.firestore()
        do {
            let snapshot = try await db.collection("patientNotes")
                .whereField("doctorId", isEqualTo: doctorId)
                .getDocuments()
            var loaded: [PatientNote] = []
            for doc in snapshot.documents { if let note = PatientNote(document: doc) { loaded.append(note) } }
            loaded.sort { $0.updatedAt > $1.updatedAt }
            await MainActor.run { self.notes = loaded }
            for note in loaded { await ensurePatientNameLoaded(note.patientId) }
        } catch { errorMessage = error.localizedDescription }
    }
    
    private func maskedName(for patientId: String) -> String { "Paciente \(patientId.prefix(6))…" }

    private func ensurePatientNameLoaded(_ patientId: String) async {
        if patientNames[patientId] != nil { return }
        let db = Firestore.firestore()
        do {
            let doc = try await db.collection("pacientes").document(patientId).getDocument()
            if let data = doc.data(), let name = data["name"] as? String {
                await MainActor.run { self.patientNames[patientId] = name }
            }
        } catch { }
    }
}

