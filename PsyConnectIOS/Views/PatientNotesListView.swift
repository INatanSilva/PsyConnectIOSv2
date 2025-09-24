import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

struct PatientNotesListView: View {
    @State private var notes: [PatientNote] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var doctorImages: [String: UIImage] = [:]
    @State private var doctorNames: [String: String] = [:]
    
    var body: some View {
        List {
            if isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else if notes.isEmpty {
                ContentUnavailableView("Nenhuma anotação", systemImage: "note.text", description: Text("Quando o doutor compartilhar, suas anotações aparecerão aqui."))
            } else {
                ForEach(notes) { note in
                    NavigationLink(destination: SharedPatientNoteView(doctorId: note.doctorId, patientId: note.patientId, doctorName: doctorNames[note.doctorId] ?? "Doutor")) {
                        HStack(spacing: 12) {
                            // Foto do doutor
                            if let image = doctorImages[note.doctorId] {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 40, height: 40)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.gray.opacity(0.2), lineWidth: 1))
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 40, height: 40)
                                    .foregroundColor(.gray)
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Atualizado em \(note.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(note.therapeuticGoals.isEmpty ? (note.feelingsAndSymptoms.isEmpty ? "Sem conteúdo" : note.feelingsAndSymptoms) : note.therapeuticGoals)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .task {
                        await loadDoctorInfo(doctorId: note.doctorId)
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
            
            // Carregar informações dos doutores
            for note in loaded {
                await loadDoctorInfo(doctorId: note.doctorId)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func loadDoctorInfo(doctorId: String) async {
        // Verificar se já temos as informações do doutor
        if doctorImages[doctorId] != nil && doctorNames[doctorId] != nil { return }
        
        let db = Firestore.firestore()
        
        // Carregar nome do doutor
        do {
            // Tenta na coleção "doutores" primeiro
            let docRef = db.collection("doutores").document(doctorId)
            let document = try await docRef.getDocument()
            
            if let data = document.data(), let name = data["name"] as? String {
                await MainActor.run {
                    self.doctorNames[doctorId] = name
                }
            }
            
            // Carregar imagem do doutor diretamente do Storage
            let storage = Storage.storage()
            let imageRef = storage.reference().child("profile_images/\(doctorId).jpg")
            
            do {
                print("Baixando imagem do Firebase Storage para doutor \(doctorId)")
                let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        self.doctorImages[doctorId] = image
                    }
                    print("Imagem carregada com sucesso para doutor \(doctorId)")
                    return
                }
            } catch {
                print("Erro ao carregar imagem do Storage para doutor \(doctorId): \(error.localizedDescription)")
                // Continua para tentar via URL
            }
            
            // Tenta carregar via URL se disponível
            if let data = document.data(), let profileImageUrl = data["profileImageURL"] as? String, !profileImageUrl.isEmpty {
                if let url = URL(string: profileImageUrl) {
                    do {
                        let (data, _) = try await URLSession.shared.data(from: url)
                        if let image = UIImage(data: data) {
                            await MainActor.run {
                                self.doctorImages[doctorId] = image
                            }
                            print("Imagem carregada via URL para doutor \(doctorId)")
                        }
                    } catch {
                        print("Erro ao carregar imagem via URL para doutor \(doctorId): \(error.localizedDescription)")
                    }
                }
            }
        } catch {
            print("Erro ao carregar informações do doutor: \(error.localizedDescription)")
        }
    }
}

