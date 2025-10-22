import Foundation
import FirebaseFirestore
import FirebaseAuth

class DoctorService: ObservableObject {
    private let notificationService = NotificationService.shared
    @Published var pendingRequests: [ConsultationRequest] = []
    @Published var acceptedPatients: [ConsultationRequest] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private var db = Firestore.firestore()
    private var listener: ListenerRegistration?
    private var processingRequests: Set<String> = []
    
    func deleteAllCancelledRequestsForTesting() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .whereField("status", isEqualTo: "Cancelada")
                .getDocuments()
            
            for document in snapshot.documents {
                try await document.reference.delete()
                print("🗑️ Consulta cancelada deletada: \(document.documentID)")
            }
            
            print("🗑️ Limpeza total concluída: \(snapshot.documents.count) consultas canceladas removidas")
        } catch {
            print("🗑️ Erro na limpeza total: \(error.localizedDescription)")
        }
    }
    
    func cleanupCancelledRequests() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            // Busca consultas canceladas antigas (mais de 1 dia)
            let oneDayAgo = Date().addingTimeInterval(-24 * 60 * 60)
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .whereField("status", isEqualTo: "Cancelada")
                .whereField("updatedAt", isLessThan: Timestamp(date: oneDayAgo))
                .getDocuments()
            
            // Deleta consultas canceladas antigas
            for document in snapshot.documents {
                try await document.reference.delete()
                print("🗑️ Consulta cancelada deletada: \(document.documentID)")
            }
            
            print("🗑️ Limpeza concluída: \(snapshot.documents.count) consultas removidas")
        } catch {
            print("🗑️ Erro na limpeza: \(error.localizedDescription)")
        }
    }
    
    func loadData() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        await MainActor.run {
            isLoading = true
        }
        
        do {
            // Busca todas as consultas do doutor (exceto canceladas antigas)
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .getDocuments()
            
            print("🔥 Documentos encontrados para o doutor \(doctorId): \(snapshot.documents.count)")
            
            let requests = snapshot.documents.compactMap { document -> ConsultationRequest? in
                let data = document.data()
                print("🔥 Processando documento: \(data)")
                
                guard let patientId = data["patientId"] as? String,
                      let patientName = data["patientName"] as? String,
                      let status = data["status"] as? String,
                      let createdAt = (data["createdAt"] as? Timestamp)?.dateValue(),
                      let date = (data["date"] as? Timestamp)?.dateValue(),
                      let time = data["time"] as? String else {
                    print("🔥 Dados inválidos no documento: \(data)")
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
                // Filtra apenas consultas relevantes (não mostra canceladas na UI)
                let activeRequests = requests.filter { $0.status != "Cancelada" }
                
                // Consultas pendentes incluem: "Pago", "Aguardando Confirmação" e "Pendente"
                self.pendingRequests = activeRequests.filter { 
                    $0.status == "Pago" || 
                    $0.status == "Aguardando Confirmação" || 
                    $0.status == "Pendente" ||
                    $0.status == "Solicitada"
                }
                self.acceptedPatients = activeRequests.filter { $0.status == "Agendada" || $0.status == "Confirmada" }
                self.isLoading = false
                
                print("🔥 Todos os status encontrados: \(requests.map { $0.status })")
                print("🔥 Status ativos (sem canceladas): \(activeRequests.map { $0.status })")
                print("🔥 Dados carregados - Pendentes: \(self.pendingRequests.count), Aceitas: \(self.acceptedPatients.count)")
                
                // Log detalhado das consultas pendentes
                for request in self.pendingRequests {
                    print("🔥 Consulta pendente: \(request.patientName) - Status: \(request.status)")
                }
                
                // Log detalhado das consultas aceitas
                for request in self.acceptedPatients {
                    print("🔥 Consulta aceita: \(request.patientName) - Status: \(request.status)")
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
            print("🔥 Erro ao carregar dados: \(error.localizedDescription)")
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
                    // Filtra apenas consultas relevantes (não mostra canceladas na UI)
                    let activeRequests = requests.filter { $0.status != "Cancelada" }
                    
                    // Consultas pendentes incluem: "Pago", "Aguardando Confirmação", "Pendente" e "Solicitada"
                    self.pendingRequests = activeRequests.filter { 
                        $0.status == "Pago" || 
                        $0.status == "Aguardando Confirmação" || 
                        $0.status == "Pendente" ||
                        $0.status == "Solicitada"
                    }
                    self.acceptedPatients = activeRequests.filter { $0.status == "Agendada" || $0.status == "Confirmada" }
                    
                    print("Listener atualizou - Pendentes: \(self.pendingRequests.count), Aceitas: \(self.acceptedPatients.count)")
                    print("Status pendentes: \(self.pendingRequests.map { $0.status })")
                    print("Status aceitas: \(self.acceptedPatients.map { $0.status })")
                }
            }
    }
    
    func handleRequest(requestId: String, accept: Bool) async {
        print("🔥 handleRequest chamado - requestId: \(requestId), accept: \(accept)")
        
        // Previne processamento múltiplo da mesma solicitação
        if processingRequests.contains(requestId) {
            print("🛑 Solicitação \(requestId) já está sendo processada. Ignorando...")
            return
        }
        
        processingRequests.insert(requestId)
        
        await MainActor.run {
            isLoading = true
        }
        
        do {
            let status = accept ? "Agendada" : "Cancelada"
            print("🔥 Status que será salvo: \(status)")
            
            // Obter informações da consulta para notificação
            let appointmentDoc = try await db.collection("appointments").document(requestId).getDocument()
            let data = appointmentDoc.data() ?? [:]
            let patientId = data["patientId"] as? String ?? ""
            let doctorName = data["doctorName"] as? String ?? ""
            
            // Atualiza o status da consulta
            try await db.collection("appointments")
                .document(requestId)
                .updateData([
                    "status": status,
                    "updatedAt": Timestamp(date: Date())
                ])
            
            // Enviar notificação para o paciente se a consulta foi aceita
            if accept && !patientId.isEmpty && !doctorName.isEmpty {
                let date = (data["date"] as? Timestamp)?.dateValue() ?? Date()
                notificationService.sendAppointmentNotification(
                    patientId: patientId,
                    doctorName: doctorName,
                    appointmentId: requestId,
                    date: date
                )
            }
            
            print("🔥 Consulta \(accept ? "aceita" : "recusada") com sucesso - Status salvo: \(status)")
            
            // Recarrega os dados
            await loadData()
            
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
            print("🔥 Erro ao processar consulta: \(error.localizedDescription)")
        }
        
        // Remove da lista de processamento
        processingRequests.remove(requestId)
    }
    
    func clearError() {
        errorMessage = nil
    }
    
    deinit {
        listener?.remove()
    }
}