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
                    // Doctor Dashboard View (to be implemented)
                    ContentView()
                }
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
    }
} 