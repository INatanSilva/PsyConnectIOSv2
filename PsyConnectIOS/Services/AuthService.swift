import Foundation

enum AuthError: Error {
    case invalidCredentials
    case networkError
    case unknownError
}

class AuthService {
    static let shared = AuthService()
    private let baseURL = "YOUR_API_BASE_URL" // TODO: Replace with your actual API URL
    
    private init() {}
    
    func login(email: String, password: String) async throws -> AuthResponse {
        let request = AuthRequest(email: email, password: password)
        
        guard let url = URL(string: "\(baseURL)/auth/login") else {
            throw AuthError.unknownError
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw AuthError.unknownError
            }
            
            switch httpResponse.statusCode {
            case 200:
                let decoder = JSONDecoder()
                return try decoder.decode(AuthResponse.self, from: data)
            case 401:
                throw AuthError.invalidCredentials
            default:
                throw AuthError.unknownError
            }
        } catch {
            throw AuthError.networkError
        }
    }
    
    func register(email: String, password: String, name: String, role: User.UserRole) async throws -> AuthResponse {
        let request = RegisterRequest(email: email, password: password, name: name, role: role)
        
        guard let url = URL(string: "\(baseURL)/auth/register") else {
            throw AuthError.unknownError
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw AuthError.unknownError
            }
            
            switch httpResponse.statusCode {
            case 201:
                let decoder = JSONDecoder()
                return try decoder.decode(AuthResponse.self, from: data)
            case 409:
                throw AuthError.invalidCredentials
            default:
                throw AuthError.unknownError
            }
        } catch {
            throw AuthError.networkError
        }
    }
}

// MARK: - Register Request
struct RegisterRequest: Codable {
    let email: String
    let password: String
    let name: String
    let role: User.UserRole
} 