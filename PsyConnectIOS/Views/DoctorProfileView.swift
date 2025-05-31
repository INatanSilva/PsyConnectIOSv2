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
    private let imageCache = ImageCacheManager.shared
    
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
        .onAppear {
            // Check cache first
            if let urlString = currentUser.profileImageURL,
               let cachedImage = imageCache.getImage(for: urlString) {
                profileImage = cachedImage
            } else {
                // If not in cache, load it
                Task {
                    await loadProfileImage()
                }
            }
        }
    }
    
    private func loadProfileImage() async {
        guard let urlString = currentUser.profileImageURL else {
            print("URL da imagem não encontrada")
            return
        }
        
        // Check cache first
        if let cachedImage = imageCache.getImage(for: urlString) {
            print("Usando imagem em cache")
            await MainActor.run { profileImage = cachedImage }
            return
        }
        
        // Get reference to Firebase Storage
        let storage = Storage.storage()
        let ref = storage.reference().child("profile_images/\(currentUser.id).jpg")
        do {
            print("Iniciando download direto do Firebase Storage")
            let data = try await ref.data(maxSize: 5 * 1024 * 1024)
            if let image = UIImage(data: data) {
                // Cache the successful image
                imageCache.setImage(image, for: urlString)
                
                await MainActor.run {
                    profileImage = image
                    print("Imagem carregada com sucesso do Firebase Storage!")
                }
            }
        } catch {
            print("Erro ao carregar do Firebase Storage: \(error)")
            print("Tentando gerar avatar padrão...")
            
            // Generate default avatar
            if let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(currentUser.name.replacingOccurrences(of: " ", with: "+"))&size=200&background=random") {
                do {
                    let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
                    if let defaultImage = UIImage(data: data) {
                        // Cache the default avatar too
                        imageCache.setImage(defaultImage, for: urlString)
                        
                        await MainActor.run {
                            profileImage = defaultImage
                            print("Avatar padrão gerado com sucesso!")
                        }
                    }
                } catch {
                    print("Erro ao gerar avatar padrão: \(error)")
                }
            }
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
            
            // Cache the new image immediately
            imageCache.setImage(image, for: imageURL)
            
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