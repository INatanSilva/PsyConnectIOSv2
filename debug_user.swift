import Foundation
import FirebaseCore
import FirebaseFirestore

// Script para verificar se o usuário existe no Firestore
// Execute este script para debugar o problema

func checkUserInFirestore() async {
    let db = Firestore.firestore()
    let userId = "kVqOTqfDmJZJAbsxXjMGbJ8HJQg1"
    
    print("Verificando usuário com ID: \(userId)")
    
    do {
        // Verificar na coleção doutores
        let doctorDoc = try await db.collection("doutores").document(userId).getDocument()
        if doctorDoc.exists {
            print("✅ Usuário encontrado na coleção 'doutores'")
            if let data = doctorDoc.data() {
                print("Dados do doutor: \(data)")
            }
        } else {
            print("❌ Usuário NÃO encontrado na coleção 'doutores'")
        }
        
        // Verificar na coleção pacientes
        let patientDoc = try await db.collection("pacientes").document(userId).getDocument()
        if patientDoc.exists {
            print("✅ Usuário encontrado na coleção 'pacientes'")
            if let data = patientDoc.data() {
                print("Dados do paciente: \(data)")
            }
        } else {
            print("❌ Usuário NÃO encontrado na coleção 'pacientes'")
        }
        
        // Listar todos os documentos nas coleções para debug
        print("\n--- Listando todos os doutores ---")
        let doctorsSnapshot = try await db.collection("doutores").getDocuments()
        for document in doctorsSnapshot.documents {
            print("Doutor ID: \(document.documentID)")
        }
        
        print("\n--- Listando todos os pacientes ---")
        let patientsSnapshot = try await db.collection("pacientes").getDocuments()
        for document in patientsSnapshot.documents {
            print("Paciente ID: \(document.documentID)")
        }
        
    } catch {
        print("Erro ao verificar usuário: \(error)")
    }
}