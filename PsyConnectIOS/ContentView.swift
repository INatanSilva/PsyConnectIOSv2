//
//  ContentView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI
import UIKit
import FirebaseFirestore
import FirebaseStorage
import FirebaseAuth

struct ContentView: View {
    let user: UserModel
    
    @State private var selectedTab = 0
    @State private var showProfile = false
    @State private var profileImage: UIImage?
    @State private var currentUser: UserModel
    @StateObject private var doctorService = DoctorService()
    
    private let imageCache = NSCache<NSString, UIImage>()
    
    init(user: UserModel) {
        self.user = user
        _currentUser = State(initialValue: user)
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Dashboard View
            NavigationView {
                ScrollView {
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
                            StatCard(
                                title: "Pacientes", 
                                value: "\(doctorService.acceptedPatients.count)", 
                                icon: "person.2.fill"
                            )
                            StatCard(
                                title: "Consultas", 
                                value: "\(doctorService.pendingRequests.count)", 
                                icon: "calendar"
                            )
                        }
                        .padding(.horizontal)
                        
                        // Pending Requests Alert
                        if !doctorService.pendingRequests.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "bell.badge")
                                        .foregroundColor(.orange)
                                    Text("Novas Solicitações")
                                        .font(.headline)
                                        .foregroundColor(.orange)
                                    Spacer()
                                    Text("\(doctorService.pendingRequests.count)")
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(.orange)
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                }
                                Text("Você tem \(doctorService.pendingRequests.count) solicitação(ões) de consulta aguardando aprovação")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                            .padding()
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(12)
                            .padding(.horizontal)
                        }
                        
                        // Today's Schedule
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Agenda de Hoje")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundColor(ColorTheme.textPrimary)
                                Spacer()
                                if doctorService.isLoading {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                }
                            }
                            .padding(.horizontal)
                            
                            if doctorService.acceptedPatients.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "calendar")
                                        .font(.title2)
                                        .foregroundColor(.gray)
                                    Text("Nenhuma consulta agendada para hoje")
                                        .font(.subheadline)
                                        .foregroundColor(.gray)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(ColorTheme.cardBackground)
                                .cornerRadius(12)
                                .padding(.horizontal)
                            } else {
                                ForEach(doctorService.acceptedPatients.prefix(3)) { appointment in
                                    RealAppointmentCard(appointment: appointment)
                                        .padding(.horizontal)
                                }
                            }
                        }
                        
                        Spacer(minLength: 20)
                    }
                }
                .refreshable {
                    await doctorService.loadData()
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
            DoctorPatientsView()
                .environmentObject(doctorService)
                .tabItem {
                    Image(systemName: "person.2.fill")
                    Text("Pacientes")
                }
                .tag(1)
            
            // Schedule View
            NavigationView {
                List {
                    Section(header: Text("Consultas Agendadas")) {
                        if doctorService.acceptedPatients.isEmpty {
                            Text("Nenhuma consulta agendada")
                                .foregroundColor(.gray)
                        } else {
                            ForEach(doctorService.acceptedPatients) { appointment in
                                RealAppointmentCard(appointment: appointment)
                            }
                        }
                    }
                }
                .navigationTitle("Agenda")
                .refreshable {
                    await doctorService.loadData()
                }
            }
            .tabItem {
                Image(systemName: "calendar")
                Text("Agenda")
            }
            .tag(2)
            
            // Notes View (Doctor)
            NavigationView {
                DoctorNotesListView()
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
            await doctorService.deleteAllCancelledRequestsForTesting()
            await doctorService.loadData()
            doctorService.setupRealtimeListener()
        }
        .environmentObject(doctorService)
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

// MARK: - Supporting Views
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

struct RealAppointmentCard: View {
    let appointment: ConsultationRequest
    @State private var patientImage: UIImage?
    private let storage = Storage.storage()
    
    var body: some View {
        HStack(spacing: 12) {
            // Avatar do Paciente
            Group {
                if let patientImage = patientImage {
                    Image(uiImage: patientImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .foregroundColor(.blue)
                }
            }
            .frame(width: 50, height: 50)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            
            // Informações da Consulta
            VStack(alignment: .leading, spacing: 4) {
                Text(appointment.patientName)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(ColorTheme.textPrimary)
                
                Text("Consulta Agendada")
                    .font(.subheadline)
                    .foregroundColor(ColorTheme.textSecondary)
                
                if let date = appointment.date {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundColor(ColorTheme.textSecondary)
                    }
                }
            }
            
            Spacer()
            
            // Horário
            VStack(alignment: .trailing, spacing: 4) {
                if let time = appointment.time {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption)
                            .foregroundColor(.blue)
                        Text(time)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }
                }
                
                // Status Badge
                Text("Agendada")
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.2))
                    .foregroundColor(.blue)
                    .cornerRadius(8)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(ColorTheme.cardBackground)
                .shadow(color: .gray.opacity(0.1), radius: 8, x: 0, y: 2)
        )
        .onAppear { loadPatientImage() }
    }
    
    private func loadPatientImage() {
        Task { await fetchPatientImage() }
    }
    
    private func fetchPatientImage() async {
        // 1) Tenta Storage: profile_images/{patientId}.jpg
        let imageRef = storage.reference().child("profile_images/\(appointment.patientId).jpg")
        do {
            let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
            if let image = UIImage(data: data) {
                await MainActor.run { self.patientImage = image }
                return
            }
        } catch {
            // Continua para tentar via URL em Firestore
        }

        // 2) Busca URL no Firestore (coleção 'pacientes' com fallback 'patients')
        let db = Firestore.firestore()
        var urlString: String?
        do {
            let doc = try await db.collection("pacientes").document(appointment.patientId).getDocument()
            if let data = doc.data() { urlString = data["profileImageURL"] as? String }
            if urlString == nil {
                let doc2 = try await db.collection("patients").document(appointment.patientId).getDocument()
                if let data2 = doc2.data() { urlString = data2["profileImageURL"] as? String }
            }
        } catch {
            // Ignora e vai para avatar padrão
        }
        if let urlString = urlString, let url = URL(string: urlString) {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                    return
                }
            } catch {
                // Continua para avatar padrão
            }
        }

        // 3) Fallback: avatar padrão
        await generateDefaultAvatar()
    }

    private func generateDefaultAvatar() async {
        let patientName = appointment.patientName.replacingOccurrences(of: " ", with: "+")
        guard let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(patientName)&size=200&background=28A745&color=fff&bold=true") else { return }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
            if let defaultImage = UIImage(data: data) {
                await MainActor.run {
                    patientImage = defaultImage
                }
            }
        } catch {
            print("Erro ao gerar avatar padrão: \(error)")
        }
    }
}

#Preview {
    ContentView(user: UserModel(id: "123", email: "test@test.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
        .environmentObject(AuthViewModel())
}
