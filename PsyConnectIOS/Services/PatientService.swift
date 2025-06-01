import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseStorage
import UIKit

class PatientService: ObservableObject {
    @Published var onlineDoctors: [Doctor] = []
    @Published var appointments: [Appointment] = []
    private let db = Firestore.firestore()
    private let imageCache = ImageCacheManager.shared
    
    func fetchOnlineDoctors() async throws {
        print("Iniciando busca por doutores...")
        
        // Primeiro tenta na coleção "doctors"
        do {
            var doctors: [Doctor] = []
            
            // Tenta primeiro na coleção "doctors"
            let snapshotDoctors = try await db.collection("doctors")
                .whereField("isOnline", isEqualTo: true)
                .getDocuments()
            
            print("Documentos encontrados em 'doctors': \(snapshotDoctors.documents.count)")
            
            if snapshotDoctors.documents.isEmpty {
                // Se não encontrou em "doctors", tenta em "doutores"
                print("Tentando buscar na coleção 'doutores'...")
                let snapshotDoutores = try await db.collection("doutores")
                    .whereField("isOnline", isEqualTo: true)
                    .getDocuments()
                
                print("Documentos encontrados em 'doutores': \(snapshotDoutores.documents.count)")
                doctors = snapshotDoutores.documents.compactMap { processDoctor(document: $0) }
            } else {
                doctors = snapshotDoctors.documents.compactMap { processDoctor(document: $0) }
            }
            
            // Ordena os doutores por nome depois de obtê-los
            doctors.sort { $0.name < $1.name }
            
            print("Total de doutores processados: \(doctors.count)")
            
            // Pré-carrega as imagens
            for doctor in doctors {
                if let urlString = doctor.profileImageURL {
                    await preloadImage(for: doctor.id, urlString: urlString)
                }
            }
            
            await MainActor.run {
                self.onlineDoctors = doctors
                print("Doutores atualizados na UI: \(self.onlineDoctors.count)")
            }
            
        } catch {
            print("❌ Erro ao buscar doutores: \(error.localizedDescription)")
            throw error
        }
    }
    
    private func processDoctor(document: QueryDocumentSnapshot) -> Doctor? {
        let data = document.data()
        print("Processando dados do doutor: \(data)")
        
        let doctor = Doctor(
            id: document.documentID,
            name: data["name"] as? String ?? "",
            specialty: data["specialty"] as? String ?? "",
            isOnline: data["isOnline"] as? Bool ?? false,
            profileImageURL: data["profileImageURL"] as? String
        )
        
        print("Doutor processado: \(doctor.name)")
        return doctor
    }
    
    private func preloadImage(for doctorId: String, urlString: String) async {
        print("Tentando pré-carregar imagem para doutor \(doctorId)")
        // If already in cache, skip download
        if imageCache.getImage(for: urlString) != nil {
            print("Imagem já em cache para doutor \(doctorId)")
            return
        }
        
        let storage = Storage.storage()
        let imageRef = storage.reference().child("profile_images/\(doctorId).jpg")
        
        do {
            print("Baixando imagem do Firebase Storage para doutor \(doctorId)")
            let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
            
            if let image = UIImage(data: data) {
                imageCache.setImage(image, for: urlString)
                print("Imagem carregada com sucesso para doutor \(doctorId)")
            }
        } catch {
            print("Erro ao carregar imagem para doutor \(doctorId): \(error.localizedDescription)")
            // Try to generate default avatar
            if let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(doctorId)&size=200&background=random") {
                do {
                    print("Tentando gerar avatar padrão para doutor \(doctorId)")
                    let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
                    if let defaultImage = UIImage(data: data) {
                        imageCache.setImage(defaultImage, for: urlString)
                        print("Avatar padrão gerado com sucesso para doutor \(doctorId)")
                    }
                } catch {
                    print("Erro ao gerar avatar padrão para doutor \(doctorId): \(error.localizedDescription)")
                }
            }
        }
    }
    
    func fetchAppointments() async throws {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        
        let snapshot = try await db.collection("appointments")
            .whereField("patientId", isEqualTo: userId)
            .order(by: "createdAt", descending: true)
            .getDocuments()
        
        let appointments: [Appointment] = snapshot.documents.compactMap { document in
            let data = document.data()
            guard let doctorName = data["doctorName"] as? String,
                  let date = (data["date"] as? Timestamp)?.dateValue(),
                  let time = data["time"] as? String,
                  let statusString = data["status"] as? String,
                  let status = AppointmentStatus(rawValue: statusString) else {
                return nil
            }
            
            return Appointment(
                id: document.documentID,
                doctorName: doctorName,
                date: date,
                time: time,
                status: status
            )
        }
        
        await MainActor.run {
            self.appointments = appointments
        }
    }
    
    func joinAppointment(appointmentId: String) async throws {
        // Implement video call joining logic here
        // This could involve generating a meeting link or token
    }
    
    func updateAppointmentStatus(appointmentId: String, status: AppointmentStatus) async throws {
        try await db.collection("appointments").document(appointmentId).updateData([
            "status": status.rawValue,
            "updatedAt": Timestamp(date: Date())
        ])
    }
    
    func sendConnectionRequest(to doctor: Doctor, patientName: String) async throws {
        let currentUserId = Auth.auth().currentUser?.uid ?? ""
        
        // Create connection request
        let requestData: [String: Any] = [
            "doctorId": doctor.id,
            "doctorName": doctor.name,
            "patientId": currentUserId,
            "patientName": patientName,
            "status": "pending",
            "createdAt": Timestamp(date: Date()),
            "type": "connection_request"
        ]
        
        // Create pending appointment
        let appointmentData: [String: Any] = [
            "doctorId": doctor.id,
            "doctorName": doctor.name,
            "patientId": currentUserId,
            "patientName": patientName,
            "status": AppointmentStatus.pending.rawValue,
            "createdAt": Timestamp(date: Date()),
            "date": Timestamp(date: Date()),
            "time": "A definir"
        ]
        
        // Salva os dados em batch para garantir consistência
        let batch = db.batch()
        
        let connectionRequestRef = db.collection("connection_requests").document()
        batch.setData(requestData, forDocument: connectionRequestRef)
        
        let appointmentRef = db.collection("appointments").document()
        batch.setData(appointmentData, forDocument: appointmentRef)
        
        try await batch.commit()
        print("Solicitação e consulta pendente criadas com sucesso!")
    }
} 