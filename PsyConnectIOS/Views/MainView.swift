import SwiftUI

struct MainView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var userData: UserModel?
    @State private var isLoading = true
    @State private var errorMessage = ""
    @State private var showError = false
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Carregando...")
                } else if let userData = userData {
                    VStack(spacing: 20) {
                        Text("Bem-vindo(a), \(userData.name)!")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Tipo de usuário: \(userData.userType == .doctor ? "Psicólogo" : "Paciente")")
                            .font(.headline)
                        
                        Button(action: {
                            do {
                                try authService.signOut()
                            } catch {
                                errorMessage = error.localizedDescription
                                showError = true
                            }
                        }) {
                            Text("Sair")
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .cornerRadius(10)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("PsyConnect")
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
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
    }
} 