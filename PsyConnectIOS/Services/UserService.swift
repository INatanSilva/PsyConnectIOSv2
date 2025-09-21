import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseStorage
import UIKit

struct UserProfile {
    let id: String
    var name: String
    var email: String
    var profileImageURL: String?
    let type: String // "patient" ou "doctor"
}

class UserService: ObservableObject {
    @Published var currentUser: UserProfile?
    @Published var isLoading = false
    @Published var error: String?
    
    private let db = Firestore.firestore()
    private let storage = Storage.storage()
    
    init() {
        loadCurrentUser()
    }
    
    func loadCurrentUser() {
        guard let userId = Auth.auth().currentUser?.uid else {
            self.error = "Usuário não autenticado"
            return
        }
        
        isLoading = true
        
        // Primeiro tenta na coleção de pacientes
        Task {
            do {
                let userDoc = try await db.collection("pacientes").document(userId).getDocument()
                
                if userDoc.exists {
                    let data = userDoc.data() ?? [:]
                    await MainActor.run {
                        self.currentUser = UserProfile(
                            id: userId,
                            name: data["name"] as? String ?? "Nome não encontrado",
                            email: data["email"] as? String ?? "Email não encontrado",
                            profileImageURL: data["profileImageURL"] as? String,
                            type: "patient"
                        )
                        self.isLoading = false
                    }
                    print("Dados do paciente carregados com sucesso")
                } else {
                    // Se não encontrar na coleção de pacientes, tenta na de doutores
                    let doctorDoc = try await db.collection("doctors").document(userId).getDocument()
                    
                    if doctorDoc.exists {
                        let data = doctorDoc.data() ?? [:]
                        await MainActor.run {
                            self.currentUser = UserProfile(
                                id: userId,
                                name: data["name"] as? String ?? "Nome não encontrado",
                                email: data["email"] as? String ?? "Email não encontrado",
                                profileImageURL: data["profileImageURL"] as? String,
                                type: "doctor"
                            )
                            self.isLoading = false
                        }
                        print("Dados do doutor carregados com sucesso")
                    } else {
                        await MainActor.run {
                            self.error = "Usuário não encontrado"
                            self.isLoading = false
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    self.error = "Erro ao carregar dados: \(error.localizedDescription)"
                    self.isLoading = false
                }
                print("Erro ao carregar usuário: \(error.localizedDescription)")
            }
        }
    }
    
    func updateProfile(name: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Usuário não autenticado"])
        }
        
        let collection = currentUser?.type == "doctor" ? "doctors" : "pacientes"
        try await db.collection(collection).document(userId).updateData([
            "name": name
        ])
        
        await MainActor.run {
            if var user = self.currentUser {
                user.name = name
                self.currentUser = user
            }
        }
    }
    
    func updateProfileImage(urlString: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Usuário não autenticado"])
        }
        let collection = currentUser?.type == "doctor" ? "doctors" : "pacientes"
        try await db.collection(collection).document(userId).updateData([
            "profileImageURL": urlString
        ])
        await MainActor.run {
            if var user = self.currentUser {
                user.profileImageURL = urlString
                self.currentUser = user
            }
        }
    }
}
