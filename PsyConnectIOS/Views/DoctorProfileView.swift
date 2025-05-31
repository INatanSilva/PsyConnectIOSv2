import SwiftUI
import FirebaseFirestore
import PhotosUI
import FirebaseStorage

struct DoctorProfileView: View {
    let user: UserModel
    
    @EnvironmentObject private var authService: FirebaseAuthService
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isOnline = true
    @State private var selectedItem: PhotosPickerItem?
    @State private var profileImage: UIImage?
    @State private var isLoading = false
    @State private var currentUser: UserModel
    
    private let storageService = StorageService()
    private let db = Firestore.firestore()
    
    init(user: UserModel) {
        self.user = user
        _currentUser = State(initialValue: user)
    }
    
    var body: some View {
        List {
            Section(header: Text("Informações Profissionais")) {
                HStack {
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        if let profileImage = profileImage {
                            Image(uiImage: profileImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable()
                                .frame(width: 60, height: 60)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    VStack(alignment: .leading) {
                        Text(currentUser.name)
                            .font(.headline)
                        Text(currentUser.email)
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
        .onChange(of: selectedItem) { newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    // Mostra a imagem local instantaneamente
                    await MainActor.run {
                        profileImage = image
                    }
                    await uploadProfileImage(image)
                }
            }
        }
        .task {
            await loadProfileImage()
        }
    }
    
    private func loadProfileImage() async {
        // Carregar imagem diretamente do Firebase Storage pelo userId
        let storage = Storage.storage() // ou Storage.storage(url: "gs://psyconnect-c68f9.firebasestorage.app")
        let ref = storage.reference().child("profile_images/\(currentUser.id).jpg")
        do {
            let data = try await ref.data(maxSize: 5 * 1024 * 1024)
            if let image = UIImage(data: data) {
                await MainActor.run {
                    profileImage = image
                }
            }
        } catch {
            print("Erro ao baixar imagem do Storage: \(error)")
        }
    }
    
    private func updateOnlineStatus(_ isOnline: Bool) {
        Task {
            do {
                try await db.collection("doutores")
                    .document(currentUser.id)
                    .updateData(["isOnline": isOnline])
            } catch {
                errorMessage = "Erro ao atualizar status: \(error.localizedDescription)"
                showError = true
            }
        }
    }
    
    private func uploadProfileImage(_ image: UIImage) async {
        isLoading = true
        do {
            let imageURL = try await storageService.uploadProfileImage(image, userId: currentUser.id)
            try await db.collection("doutores")
                .document(currentUser.id)
                .updateData(["profileImageURL": imageURL])
            // Buscar o usuário atualizado do Firestore
            let doc = try await db.collection("doutores").document(currentUser.id).getDocument()
            if let data = doc.data() {
                await MainActor.run {
                    currentUser = UserModel(
                        id: data["id"] as? String ?? "",
                        email: data["email"] as? String ?? "",
                        userType: .doctor,
                        name: data["name"] as? String ?? "",
                        createdAt: Date(timeIntervalSince1970: data["createdAt"] as? TimeInterval ?? 0),
                        profileImageURL: data["profileImageURL"] as? String
                    )
                }
            }
        } catch {
            errorMessage = "Erro ao fazer upload da imagem: \(error.localizedDescription)"
            showError = true
        }
        isLoading = false
    }
}

#Preview {
    DoctorProfileView(user: UserModel(id: "123", email: "preview@example.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
} 