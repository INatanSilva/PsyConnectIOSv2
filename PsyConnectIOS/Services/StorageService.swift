import Foundation
import FirebaseStorage
import UIKit

class StorageService {
    private let storage = Storage.storage()
    
    func uploadProfileImage(_ image: UIImage, userId: String) async throws -> String {
        // Convert image to data
        guard let imageData = image.jpegData(compressionQuality: 0.5) else {
            throw NSError(domain: "StorageService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert image to data"])
        }
        
        // Create a reference to the file location
        let storageRef = storage.reference().child("profile_images/\(userId).jpg")
        
        // Upload the image data
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        _ = try await storageRef.putDataAsync(imageData, metadata: metadata)
        
        // Get the download URL
        let downloadURL = try await storageRef.downloadURL()
        return downloadURL.absoluteString
    }
    
    func deleteProfileImage(userId: String) async throws {
        let storageRef = storage.reference().child("profile_images/\(userId).jpg")
        try await storageRef.delete()
    }
} 