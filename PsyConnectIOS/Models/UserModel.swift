import Foundation

enum UserType: String, Codable {
    case doctor = "doctor"
    case patient = "patient"
}

struct UserModel: Codable {
    let id: String
    let email: String
    let userType: UserType
    let name: String
    let createdAt: Date
    
    var dictionary: [String: Any] {
        return [
            "id": id,
            "email": email,
            "userType": userType.rawValue,
            "name": name,
            "createdAt": createdAt.timeIntervalSince1970
        ]
    }
} 