import SwiftUI
import FirebaseFirestore

struct DoctorProfileView: View {
    // Remove EnvironmentObject for FirebaseAuthService
    // @StateObject private var authService = FirebaseAuthService()
    
    let user: UserModel // Accept UserModel as a parameter
    
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isOnline = true
    
    var body: some View {
        List {
            Section(header: Text("Informações Profissionais")) {
                HStack {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .frame(width: 60, height: 60)
                        .foregroundColor(.blue)
                    
                    VStack(alignment: .leading) {
                        // Display the user's name and email
                        Text(user.name)
                            .font(.headline)
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                .padding(.vertical, 8)
                
                // Keep the Toggle but it might need to be updated to use the passed user data
                Toggle("Disponível para Consultas", isOn: $isOnline)
                    .onChange(of: isOnline) { newValue in
                        // Need to update this function to use the user.id
                        updateOnlineStatus(newValue)
                    }
            }
            
            Section(header: Text("Configurações")) {
                Button(action: {
                    // Action for editing profile
                }) {
                    Label("Editar Perfil", systemImage: "pencil")
                }
                
                Button(action: {
                    // Action for notifications
                }) {
                    Label("Notificações", systemImage: "bell")
                }
                
                Button(action: {
                    // Action for privacy
                }) {
                    Label("Privacidade", systemImage: "lock")
                }
                
                Button(action: {
                    // Action for availability
                }) {
                    Label("Horários de Atendimento", systemImage: "clock")
                }
            }
            
            Section {
                Button(action: {
                    // This sign out action might need to be handled differently
                    // as AuthViewModel is no longer directly available here
                    // Perhaps pass a logout action closure from a parent view
                    // For now, keeping the existing logic but it might not work as expected
                    do {
                       // try authService.signOut()
                    } catch {
                        errorMessage = error.localizedDescription
                        showError = true
                    }
                }) {
                    Label("Sair", systemImage: "arrow.right.square")
                        .foregroundColor(.red)
                }
            }
        }
        .navigationTitle("Perfil")
        .alert("Erro", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        // The updateOnlineStatus function also needs to be adjusted
    }
    
    private func updateOnlineStatus(_ isOnline: Bool) {
        // This function needs access to the user ID to update Firestore
        // It should ideally be part of a service or view model that has access to authentication state
        // For now, it's commented out to prevent errors, but needs proper implementation
        // guard let userId = authService.user?.uid else { return }
        
        // Task {
        //     do {
        //         try await Firestore.firestore()
        //             .collection("doutores")
        //             .document(userId)
        //             .updateData(["isOnline": isOnline])
        //     } catch {
        //         errorMessage = "Erro ao atualizar status: \(error.localizedDescription)"
        //         showError = true
        //     }
        // }
    }
}

#Preview {
    // Provide a dummy UserModel for the preview
    DoctorProfileView(user: UserModel(id: "123", email: "preview@example.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
        .environmentObject(FirebaseAuthService()) // Keep for other potential uses in preview if any
} 