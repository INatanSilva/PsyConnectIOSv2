import Foundation
import FirebaseFirestore
import FirebaseAuth

class DoctorService: ObservableObject {
    @Published var pendingRequests: [ConsultationRequest] = []
    @Published var acceptedPatients: [ConsultationRequest] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private var db = Firestore.firestore()
    private var listener: ListenerRegistration?
    
    func loadData() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        await MainActor.run {
            isLoading = true
        }
        
        do {
            // Busca todas as consultas do doutor
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .getDocuments()
            
            print("Documentos encontrados para o doutor \(doctorId): \(snapshot.documents.count)")
            
            let requests = snapshot.documents.compactMap { document -> ConsultationRequest? in
                let data = document.data()
                print("Processando documento: \(data)")
                
                guard let patientId = data["patientId"] as? String,
                      let patientName = data["patientName"] as? String,
                      let status = data["status"] as? String,
                      let createdAt = (data["createdAt"] as? Timestamp)?.dateValue(),
                      let date = (data["date"] as? Timestamp)?.dateValue(),
                      let time = data["time"] as? String else {
                    print("Dados inválidos no documento: \(data)")
                    return nil
                }
                
                return ConsultationRequest(
                    id: document.documentID,
                    patientId: patientId,
                    patientName: patientName,
                    createdAt: createdAt,
                    status: status,
                    type: "appointment",
                    date: date,
                    time: time
                )
            }
            
            await MainActor.run {
                self.pendingRequests = requests.filter { $0.status == "Aguardando Confirmação" }
                self.acceptedPatients = requests.filter { $0.status == "Agendada" }
                self.isLoading = false
                print("Dados carregados - Pendentes: \(self.pendingRequests.count), Aceitas: \(self.acceptedPatients.count)")
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
            print("Erro ao carregar dados: \(error.localizedDescription)")
        }
    }
    
    func setupRealtimeListener() {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        print("Configurando listener em tempo real para o doutor: \(doctorId)")
        
        listener?.remove() // Remove existing listener if any
        
        listener = db.collection("appointments")
            .whereField("doctorId", isEqualTo: doctorId)
            .addSnapshotListener { [weak self] querySnapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Erro no listener: \(error.localizedDescription)")
                    return
                }
                
                guard let documents = querySnapshot?.documents else {
                    print("Nenhum documento encontrado")
                    return
                }
                
                print("Listener detectou \(documents.count) documentos")
                
                let requests = documents.compactMap { document -> ConsultationRequest? in
                    let data = document.data()
                    
                    guard let patientId = data["patientId"] as? String,
                          let patientName = data["patientName"] as? String,
                          let status = data["status"] as? String,
                          let createdAt = (data["createdAt"] as? Timestamp)?.dateValue(),
                          let date = (data["date"] as? Timestamp)?.dateValue(),
                          let time = data["time"] as? String else {
                        return nil
                    }
                    
                    return ConsultationRequest(
                        id: document.documentID,
                        patientId: patientId,
                        patientName: patientName,
                        createdAt: createdAt,
                        status: status,
                        type: "appointment",
                        date: date,
                        time: time
                    )
                }
                
                DispatchQueue.main.async {
                    self.pendingRequests = requests.filter { $0.status == "Aguardando Confirmação" }
                    self.acceptedPatients = requests.filter { $0.status == "Agendada" }
                    print("Listener atualizou - Pendentes: \(self.pendingRequests.count), Aceitas: \(self.acceptedPatients.count)")
                }
            }
    }
    
    func handleRequest(requestId: String, accept: Bool) async {
        await MainActor.run {
            isLoading = true
        }
        
        do {
            let status = accept ? "Agendada" : "Cancelada"
            
            // Atualiza o status da consulta
            try await db.collection("appointments")
                .document(requestId)
                .updateData([
                    "status": status,
                    "updatedAt": Timestamp(date: Date())
                ])
            
            print("Consulta \(accept ? "aceita" : "recusada") com sucesso")
            
            // Recarrega os dados
            await loadData()
            
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
            print("Erro ao processar consulta: \(error.localizedDescription)")
        }
    }
    
    func clearError() {
        errorMessage = nil
    }
    
    deinit {
        listener?.remove()
    }
} 