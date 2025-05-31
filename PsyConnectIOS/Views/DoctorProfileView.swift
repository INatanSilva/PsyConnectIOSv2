import SwiftUI
import FirebaseFirestore

struct DoctorProfileView: View {
    @StateObject private var authService = FirebaseAuthService()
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
                        Text("Nome do Psicólogo")
                            .font(.headline)
                        Text("email@exemplo.com")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                .padding(.vertical, 8)
                
                Toggle("Disponível para Consultas", isOn: $isOnline)
                    .onChange(of: isOnline) { newValue in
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
                    do {
                        try authService.signOut()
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
    }
    
    private func updateOnlineStatus(_ isOnline: Bool) {
        guard let userId = authService.user?.uid else { return }
        
        Task {
            do {
                try await Firestore.firestore()
                    .collection("doutores")
                    .document(userId)
                    .updateData(["isOnline": isOnline])
            } catch {
                errorMessage = "Erro ao atualizar status: \(error.localizedDescription)"
                showError = true
            }
        }
    }
}

#Preview {
    DoctorProfileView()
} 