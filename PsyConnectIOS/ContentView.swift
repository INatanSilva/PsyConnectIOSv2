//
//  ContentView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI
import FirebaseFirestore
import FirebaseStorage

struct ContentView: View {
    let user: UserModel
    
    @State private var selectedTab = 0
    @State private var showProfile = false
    @State private var profileImage: UIImage?
    @State private var currentUser: UserModel
    
    private let imageCache = NSCache<NSString, UIImage>()
    private let maxRetries = 3
    
    init(user: UserModel) {
        self.user = user
        _currentUser = State(initialValue: user)
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Dashboard View
            NavigationView {
                VStack(spacing: 20) {
                    // Header
                    HStack {
                        if currentUser.userType == .doctor {
                            Text("Doutor, \(currentUser.name)")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(ColorTheme.textPrimary)
                        }
                        Spacer()
                        Button(action: {
                            showProfile = true
                        }) {
                            if let profileImage = profileImage {
                                Image(uiImage: profileImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 36, height: 36)
                                    .clipShape(Circle())
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .font(.title)
                                    .foregroundColor(ColorTheme.primary)
                            }
                        }
                        .sheet(isPresented: $showProfile, onDismiss: {
                            Task {
                                if let updatedUser = await fetchUpdatedUser() {
                                    await MainActor.run {
                                        currentUser = updatedUser
                                    }
                                    await loadProfileImage(from: updatedUser)
                                }
                            }
                        }) {
                            DoctorProfileView(user: currentUser)
                        }
                    }
                    .padding()
                    
                    // Quick Stats
                    HStack(spacing: 15) {
                        StatCard(title: "Pacientes", value: "24", icon: "person.2.fill")
                        StatCard(title: "Consultas", value: "8", icon: "calendar")
                    }
                    .padding(.horizontal)
                    
                    // Today's Schedule
                    VStack(alignment: .leading) {
                        Text("Agenda de Hoje")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(ColorTheme.textPrimary)
                            .padding(.horizontal)
                        
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(1...3, id: \.self) { _ in
                                    SimpleAppointmentCard()
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    Spacer()
                }
                .navigationBarHidden(true)
                .background(ColorTheme.background)
            }
            .tabItem {
                Image(systemName: "house.fill")
                Text("Início")
            }
            .tag(0)
            
            // Patients View
            NavigationView {
                Text("Lista de Pacientes")
                    .navigationTitle("Pacientes")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "person.2.fill")
                Text("Pacientes")
            }
            .tag(1)
            
            // Schedule View
            NavigationView {
                Text("Agenda")
                    .navigationTitle("Agenda")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "calendar")
                Text("Agenda")
            }
            .tag(2)
            
            // Notes View
            NavigationView {
                Text("Anotações")
                    .navigationTitle("Anotações")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "note.text")
                Text("Anotações")
            }
            .tag(3)
        }
        .accentColor(ColorTheme.primary)
        .task {
            await loadProfileImage(from: currentUser)
        }
    }
    
    func fetchUpdatedUser() async -> UserModel? {
        let db = Firestore.firestore()
        do {
            let doc = try await db.collection("doutores").document(user.id).getDocument()
            if let data = doc.data() {
                return UserModel(
                    id: data["id"] as? String ?? "",
                    email: data["email"] as? String ?? "",
                    userType: .doctor,
                    name: data["name"] as? String ?? "",
                    createdAt: Date(timeIntervalSince1970: data["createdAt"] as? TimeInterval ?? 0),
                    profileImageURL: data["profileImageURL"] as? String
                )
            }
        } catch {
            print("Erro ao buscar usuário atualizado: \(error)")
        }
        return nil
    }
    
    func loadProfileImage(from user: UserModel) async {
        guard let urlString = user.profileImageURL else {
            print("URL da imagem não encontrada")
            await MainActor.run { profileImage = nil }
            return
        }
        
        // Check cache first
        if let cachedImage = imageCache.object(forKey: urlString as NSString) {
            print("Usando imagem em cache")
            await MainActor.run { profileImage = cachedImage }
            return
        }
        
        // Get reference to Firebase Storage
        let storage = Storage.storage()
        let storageRef = storage.reference()
        let imageRef = storageRef.child("profile_images/\(user.id).jpg")
        
        do {
            print("Iniciando download direto do Firebase Storage")
            let maxSize: Int64 = 5 * 1024 * 1024 // 5MB max size
            let data = try await imageRef.data(maxSize: maxSize)
            
            guard let image = UIImage(data: data) else {
                print("Dados da imagem inválidos")
                await MainActor.run { profileImage = nil }
                return
            }
            
            // Cache the successful image
            imageCache.setObject(image, forKey: urlString as NSString)
            
            await MainActor.run {
                profileImage = image
                print("Imagem carregada com sucesso do Firebase Storage!")
            }
        } catch {
            print("Erro ao carregar do Firebase Storage: \(error.localizedDescription)")
            print("Tentando gerar avatar padrão...")
            
            // Generate default avatar
            if let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(user.name.replacingOccurrences(of: " ", with: "+"))&size=200&background=random") {
                do {
                    let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
                    if let defaultImage = UIImage(data: data) {
                        await MainActor.run { 
                            profileImage = defaultImage
                            print("Avatar padrão gerado com sucesso!")
                        }
                    }
                } catch {
                    print("Erro ao gerar avatar padrão: \(error.localizedDescription)")
                    await MainActor.run { profileImage = nil }
                }
            }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        VStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(ColorTheme.primary)
            Text(value)
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(ColorTheme.textPrimary)
            Text(title)
                .font(.caption)
                .foregroundColor(ColorTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(ColorTheme.cardBackground)
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct SimpleAppointmentCard: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Maria Silva")
                    .font(.headline)
                    .foregroundColor(ColorTheme.textPrimary)
                Text("Consulta Regular")
                    .font(.subheadline)
                    .foregroundColor(ColorTheme.textSecondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("14:00")
                    .font(.headline)
                    .foregroundColor(ColorTheme.textPrimary)
                Text("45 min")
                    .font(.caption)
                    .foregroundColor(ColorTheme.textSecondary)
            }
        }
        .padding()
        .background(ColorTheme.cardBackground)
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

#Preview {
    ContentView(user: UserModel(id: "123", email: "test@test.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
        .environmentObject(AuthViewModel())
}
