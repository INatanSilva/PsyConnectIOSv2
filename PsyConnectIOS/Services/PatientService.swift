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
        let snapshot = try await db.collection("doutores")
            .whereField("isOnline", isEqualTo: true)
            .getDocuments()
        
        let doctors = snapshot.documents.compactMap { document -> Doctor? in
            let data = document.data()
            let doctor = Doctor(
                id: document.documentID,
                name: data["name"] as? String ?? "",
                specialty: data["specialty"] as? String ?? "",
                isOnline: data["isOnline"] as? Bool ?? false,
                profileImageURL: data["profileImageURL"] as? String
            )
            
            // Pre-load and cache the image
            if let urlString = doctor.profileImageURL {
                Task {
                    await preloadImage(for: doctor.id, urlString: urlString)
                }
            }
            
            return doctor
        }
        
        await MainActor.run {
            self.onlineDoctors = doctors
        }
    }
    
    private func preloadImage(for doctorId: String, urlString: String) async {
        // If already in cache, skip download
        if imageCache.getImage(for: urlString) != nil {
            print("Imagem já em cache, pulando download")
            return
        }
        
        let storage = Storage.storage()
        let imageRef = storage.reference().child("profile_images/\(doctorId).jpg")
        
        do {
            print("Pré-carregando imagem do Firebase Storage")
            let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
            
            if let image = UIImage(data: data) {
                imageCache.setImage(image, for: urlString)
                print("Imagem pré-carregada e em cache")
            }
        } catch {
            print("Erro ao pré-carregar imagem: \(error.localizedDescription)")
            // Try to generate default avatar
            if let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(doctorId)&size=200&background=random") {
                do {
                    let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
                    if let defaultImage = UIImage(data: data) {
                        imageCache.setImage(defaultImage, for: urlString)
                        print("Avatar padrão gerado e em cache")
                    }
                } catch {
                    print("Erro ao gerar avatar padrão: \(error.localizedDescription)")
                }
            }
        }
    }
    
    func fetchAppointments() async throws {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        
        let snapshot = try await db.collection("consultas")
            .whereField("patientId", isEqualTo: userId)
            .order(by: "date", descending: false)
            .getDocuments()
        
        DispatchQueue.main.async {
            self.appointments = snapshot.documents.compactMap { document in
                let data = document.data()
                let timestamp = data["date"] as? Timestamp
                let date = timestamp?.dateValue() ?? Date()
                
                return Appointment(
                    id: document.documentID,
                    doctorName: data["doctorName"] as? String ?? "",
                    date: date,
                    time: data["time"] as? String ?? "",
                    status: AppointmentStatus(rawValue: data["status"] as? String ?? "") ?? .scheduled
                )
            }
        }
    }
    
    func joinAppointment(appointmentId: String) async throws {
        // Implement video call joining logic here
        // This could involve generating a meeting link or token
    }
    
    func updateAppointmentStatus(appointmentId: String, status: AppointmentStatus) async throws {
        try await db.collection("consultas").document(appointmentId).updateData([
            "status": status.rawValue
        ])
    }
} 