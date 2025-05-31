import Foundation
import FirebaseStorage
import UIKit

class StorageService {
    private let storage = Storage.storage()
    
    func uploadProfileImage(_ image: UIImage, userId: String) async throws -> String {
        print("Iniciando upload para o Storage")
        guard let imageData = image.jpegData(compressionQuality: 0.5) else {
            print("Falha ao converter imagem para Data")
            throw NSError(domain: "StorageService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert image to data"])
        }
        let storageRef = storage.reference().child("profile_images/\(userId).jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        do {
            print("Enviando dados para o Storage...")
            _ = try await storageRef.putDataAsync(imageData, metadata: metadata)
            print("Upload concluído")
            let downloadURL = try await storageRef.downloadURL()
            print("URL gerada pelo Firebase: \(downloadURL.absoluteString)")
            return downloadURL.absoluteString
        } catch {
            print("Erro detalhado ao fazer upload: \(error)")
            throw error
        }
    }
    
    func deleteProfileImage(userId: String) async throws {
        let storageRef = storage.reference().child("profile_images/\(userId).jpg")
        try await storageRef.delete()
    }
} 