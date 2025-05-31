import SwiftUI

struct MainView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var userData: UserModel?
    @State private var isLoading = true
    @State private var errorMessage = ""
    @State private var showError = false
    
    var body: some View {
        Group {
            if isLoading {
                ProgressView("Carregando...")
            } else if let userData = userData {
                if userData.userType == .patient {
                    PatientDashboardView()
                } else {
                    // Doctor Dashboard View
                    ContentView(user: userData)
                }
            } else {
                 // Handle case where userData is nil and not loading, maybe show an error or go back to login
                 Text("Erro ao carregar dados do usuário.") // Or a more sophisticated error view
            }
        }
        .task {
            do {
                userData = try await authService.getUserData()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isLoading = false
        }
        .alert("Erro", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .environmentObject(authService) // Keep authService in environment for other views if needed
    }
} 