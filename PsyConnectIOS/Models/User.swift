import Foundation

struct User: Codable, Identifiable {
    let id: String
    let email: String
    let name: String
    let role: UserRole
    var profileImage: String?
    var bio: String?
    
    enum UserRole: String, Codable {
        case patient
        case psychologist
    }
}

// MARK: - Authentication Response
struct AuthResponse: Codable {
    let user: User
    let token: String
}

// MARK: - Authentication Request
struct AuthRequest: Codable {
    let email: String
    let password: String
} 