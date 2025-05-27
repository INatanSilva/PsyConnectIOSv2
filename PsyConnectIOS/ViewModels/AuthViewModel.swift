import Foundation
import SwiftUI

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUser: User?
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let authService = AuthService.shared
    
    func login(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await authService.login(email: email, password: password)
            currentUser = response.user
            isAuthenticated = true
            // TODO: Save token to secure storage
        } catch AuthError.invalidCredentials {
            errorMessage = "Credenciais inválidas"
        } catch AuthError.networkError {
            errorMessage = "Erro de conexão. Verifique sua internet"
        } catch {
            errorMessage = "Ocorreu um erro inesperado"
        }
        
        isLoading = false
    }
    
    func register(email: String, password: String, name: String, role: User.UserRole) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await authService.register(email: email, password: password, name: name, role: role)
            currentUser = response.user
            isAuthenticated = true
            // TODO: Save token to secure storage
        } catch AuthError.invalidCredentials {
            errorMessage = "Email já cadastrado"
        } catch AuthError.networkError {
            errorMessage = "Erro de conexão. Verifique sua internet"
        } catch {
            errorMessage = "Ocorreu um erro inesperado"
        }
        
        isLoading = false
    }
    
    func logout() {
        currentUser = nil
        isAuthenticated = false
        // TODO: Clear token from secure storage
    }
} 