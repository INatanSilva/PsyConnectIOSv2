import SwiftUI
import FirebaseFirestore
import FirebaseAuth

struct ConsultationRequest: Identifiable {
    let id: String
    let patientId: String
    let patientName: String
    let createdAt: Date
    let status: String
}

class DoctorPatientsViewModel: ObservableObject {
    @Published var pendingRequests: [ConsultationRequest] = []
    @Published var acceptedPatients: [ConsultationRequest] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private var db = Firestore.firestore()
    private var listener: ListenerRegistration?
    
    init() {
        setupListener()
    }
    
    func setupListener() {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        listener?.remove() // Remove existing listener if any
        
        listener = db.collection("appointments")
            .whereField("doctorId", isEqualTo: doctorId)
            .addSnapshotListener { [weak self] querySnapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    self.errorMessage = error.localizedDescription
                    return
                }
                
                guard let documents = querySnapshot?.documents else {
                    self.errorMessage = "No documents found"
                    return
                }
                
                let requests = documents.compactMap { document -> ConsultationRequest? in
                    let data = document.data()
                    
                    guard let patientId = data["patientId"] as? String,
                          let patientName = data["patientName"] as? String,
                          let status = data["status"] as? String,
                          let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() else {
                        return nil
                    }
                    
                    return ConsultationRequest(
                        id: document.documentID,
                        patientId: patientId,
                        patientName: patientName,
                        createdAt: createdAt,
                        status: status
                    )
                }
                
                self.pendingRequests = requests.filter { $0.status == "Aguardando Confirmação" }
                self.acceptedPatients = requests.filter { $0.status == "Agendada" }
            }
    }
    
    func handleRequest(requestId: String, accept: Bool) async {
        do {
            let status = accept ? "Agendada" : "Cancelada"
            try await db.collection("appointments").document(requestId).updateData([
                "status": status,
                "updatedAt": Timestamp(date: Date())
            ])
            
            // If accepted, we might want to create or update additional records
            if accept {
                // Here you could add logic to create a new appointment slot
                // or update other related records
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    deinit {
        listener?.remove()
    }
}

struct DoctorPatientsView: View {
    @StateObject private var viewModel = DoctorPatientsViewModel()
    
    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Solicitações Pendentes")) {
                    if viewModel.pendingRequests.isEmpty {
                        Text("Nenhuma solicitação pendente")
                            .foregroundColor(.gray)
                    } else {
                        ForEach(viewModel.pendingRequests) { request in
                            RequestCard(request: request) { accepted in
                                Task {
                                    await viewModel.handleRequest(requestId: request.id, accept: accepted)
                                }
                            }
                        }
                    }
                }
                
                Section(header: Text("Pacientes Aceitos")) {
                    if viewModel.acceptedPatients.isEmpty {
                        Text("Nenhum paciente aceito")
                            .foregroundColor(.gray)
                    } else {
                        ForEach(viewModel.acceptedPatients) { patient in
                            AcceptedPatientRow(patient: patient)
                        }
                    }
                }
            }
            .navigationTitle("Pacientes")
            .alert("Erro", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") {
                    viewModel.errorMessage = nil
                }
            } message: {
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }
}

struct RequestCard: View {
    let request: ConsultationRequest
    let onResponse: (Bool) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading) {
                    Text(request.patientName)
                        .font(.headline)
                    Text("Solicitado em: \(request.createdAt.formatted())")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                Spacer()
            }
            
            HStack(spacing: 12) {
                Button(action: { onResponse(false) }) {
                    Text("Recusar")
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .cornerRadius(8)
                }
                
                Button(action: { onResponse(true) }) {
                    Text("Aceitar")
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .cornerRadius(8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct AcceptedPatientRow: View {
    let patient: ConsultationRequest
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(patient.patientName)
                    .font(.headline)
                Text("Aceito em: \(patient.createdAt.formatted())")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
    }
}

#Preview {
    DoctorPatientsView()
} 