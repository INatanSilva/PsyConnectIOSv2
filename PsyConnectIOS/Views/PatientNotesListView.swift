import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct PatientNotesListView: View {
    @State private var notes: [PatientNote] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        List {
            if isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else if notes.isEmpty {
                ContentUnavailableView("Nenhuma anotação", systemImage: "note.text", description: Text("Quando o doutor compartilhar, suas anotações aparecerão aqui."))
            } else {
                ForEach(notes) { note in
                    NavigationLink(destination: SharedPatientNoteView(doctorId: note.doctorId, patientId: note.patientId, doctorName: "Doutor")) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Atualizado em \(note.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(note.therapeuticGoals.isEmpty ? (note.feelingsAndSymptoms.isEmpty ? "Sem conteúdo" : note.feelingsAndSymptoms) : note.therapeuticGoals)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
        .navigationTitle("Minhas Anotações")
        .task { await loadNotes() }
        .refreshable { await loadNotes() }
        .alert("Erro", isPresented: .constant(errorMessage != nil)) { Button("OK") { errorMessage = nil } } message: { Text(errorMessage ?? "") }
    }
    
    private func loadNotes() async {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        isLoading = true
        defer { isLoading = false }
        let db = Firestore.firestore()
        do {
            let snapshot = try await db.collection("patientNotes")
                .whereField("patientId", isEqualTo: userId)
                .whereField("shareWithPatient", isEqualTo: true)
                .getDocuments()
            var loaded: [PatientNote] = []
            for doc in snapshot.documents {
                if let note = PatientNote(document: doc) { loaded.append(note) }
            }
            loaded.sort { $0.updatedAt > $1.updatedAt }
            await MainActor.run { self.notes = loaded }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

