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
    @State private var showAvailabilityManagement = false
    @StateObject private var doctorService = DoctorService()
    @StateObject private var callService = CallService()
    
    private let imageCache = NSCache<NSString, UIImage>()
    
    init(user: UserModel) {
        self.user = user
        _currentUser = State(initialValue: user)
    }
    
    var body: some View {
        return TabView(selection: $selectedTab) {
            // Dashboard View
            NavigationView {
                ZStack {
                    // Background gradient
                    LinearGradient(
                        gradient: Gradient(colors: [
                            ColorTheme.primary.opacity(0.05),
                            ColorTheme.secondary.opacity(0.02),
                            Color.white
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                    
                    ScrollView {
                        VStack(spacing: 24) {
                            // Modern Header
                            VStack(spacing: 16) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Bem-vindo de volta!")
                                            .font(.subheadline)
                                            .foregroundColor(ColorTheme.textSecondary)
                                        
                                        if currentUser.userType == .doctor {
                                            Text("Dr. \(currentUser.name)")
                                                .font(.title)
                                                .fontWeight(.bold)
                                                .foregroundColor(ColorTheme.textPrimary)
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        showProfile = true
                                    }) {
                                        ZStack {
                                            Circle()
                                                .fill(
                                                    LinearGradient(
                                                        gradient: Gradient(colors: [ColorTheme.primary.opacity(0.1), ColorTheme.accent.opacity(0.1)]),
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .frame(width: 50, height: 50)
                                            
                                            if let profileImage = profileImage {
                                                Image(uiImage: profileImage)
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 44, height: 44)
                                                    .clipShape(Circle())
                                            } else {
                                                Image(systemName: "person.circle.fill")
                                                    .font(.title)
                                                    .foregroundColor(ColorTheme.primary)
                                            }
                                        }
                                        .shadow(color: ColorTheme.primary.opacity(0.2), radius: 8, x: 0, y: 4)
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
                                
                                // Date and time info
                                HStack {
                                    Image(systemName: "calendar")
                                        .foregroundColor(ColorTheme.primary)
                                    Text(Date().formatted(date: .complete, time: .omitted))
                                        .font(.subheadline)
                                        .foregroundColor(ColorTheme.textSecondary)
                                    Spacer()
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 10)
                            
                            // Quick Stats
                            VStack(alignment: .leading, spacing: 16) {
                                Text("Estatísticas de Hoje")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(ColorTheme.textPrimary)
                                    .padding(.horizontal, 20)
                                
                                if doctorService.isLoading {
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                                        ForEach(0..<4, id: \.self) { _ in
                                            RoundedRectangle(cornerRadius: 16)
                                                .fill(Color.gray.opacity(0.2))
                                                .frame(height: 100)
                                                .overlay(
                                                    ProgressView()
                                                        .progressViewStyle(CircularProgressViewStyle(tint: ColorTheme.primary))
                                                )
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                } else {
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                                        ModernStatCard(title: "Consultas Agendadas", value: "\(doctorService.acceptedPatients.count)", icon: "calendar.badge.checkmark", color: ColorTheme.primary)
                                        ModernStatCard(title: "Solicitações Pendentes", value: "\(doctorService.pendingRequests.count)", icon: "clock.badge.exclamationmark", color: ColorTheme.accent)
                                        ModernStatCard(title: "Total Pacientes", value: "\(doctorService.acceptedPatients.count + doctorService.pendingRequests.count)", icon: "person.3.fill", color: ColorTheme.secondary)
                                        ModernStatCard(title: "Avaliação", value: "4.8", icon: "star.fill", color: .orange)
                                    }
                                    .padding(.horizontal, 20)
                                }
                            }
                            
                            // Pending Requests Alert
                            if !doctorService.pendingRequests.isEmpty {
                                VStack(spacing: 16) {
                                    HStack {
                                        ZStack {
                                            Circle()
                                                .fill(Color.orange.opacity(0.1))
                                                .frame(width: 40, height: 40)
                                            
                                            Image(systemName: "bell.badge")
                                                .font(.title3)
                                                .foregroundColor(.orange)
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Solicitações Pendentes")
                                                .font(.headline)
                                                .fontWeight(.semibold)
                                                .foregroundColor(ColorTheme.textPrimary)
                                            
                                            Text("Você tem \(doctorService.pendingRequests.count) nova(s) solicitação(ões)")
                                                .font(.subheadline)
                                                .foregroundColor(ColorTheme.textSecondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Text("\(doctorService.pendingRequests.count)")
                                            .font(.caption)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(
                                                Capsule()
                                                    .fill(Color.orange)
                                            )
                                    }
                                    
                                    Button(action: {
                                        selectedTab = 1 // Navigate to patients tab
                                    }) {
                                        HStack {
                                            Text("Ver Solicitações")
                                                .font(.subheadline)
                                                .fontWeight(.semibold)
                                            
                                            Image(systemName: "arrow.right")
                                                .font(.caption)
                                        }
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(
                                            LinearGradient(
                                                gradient: Gradient(colors: [Color.orange, Color.orange.opacity(0.8)]),
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                                .padding(20)
                                .background(
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(Color.orange.opacity(0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(Color.orange.opacity(0.2), lineWidth: 1)
                                        )
                                )
                                .padding(.horizontal, 20)
                            }
                            
                            // Gerenciar Disponibilidade
                            VStack(spacing: 12) {
                                Button(action: {
                                    showAvailabilityManagement = true
                                }) {
                                    HStack {
                                        Image(systemName: "calendar.badge.clock")
                                        Text("Gerenciar Disponibilidade")
                                    }
                                    .foregroundColor(.white)
                                    .padding()
                                    .background(ColorTheme.primary)
                                    .cornerRadius(10)
                                }
                                .padding(.horizontal)
                                
                                Text("Configure seus horários de atendimento")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                    .padding(.horizontal)
                            }
                            
                            // Próximas Consultas
                            VStack(alignment: .leading, spacing: 16) {
                                HStack {
                                    Text("Próximas Consultas")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(ColorTheme.textPrimary)
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        selectedTab = 2 // Navigate to schedule tab
                                    }) {
                                        Text("Ver todas")
                                            .font(.subheadline)
                                            .foregroundColor(ColorTheme.primary)
                                    }
                                    
                                    if doctorService.isLoading {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: ColorTheme.primary))
                                            .scaleEffect(0.8)
                                            .frame(width: 20, height: 20)
                                    }
                                }
                                .padding(.horizontal, 20)
                                
                                if doctorService.isLoading {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 16) {
                                            ForEach(0..<3, id: \.self) { _ in
                                                RoundedRectangle(cornerRadius: 20)
                                                    .fill(Color.gray.opacity(0.2))
                                                    .frame(width: 160, height: 140)
                                                    .overlay(
                                                        ProgressView()
                                                            .progressViewStyle(CircularProgressViewStyle(tint: ColorTheme.primary))
                                                    )
                                            }
                                        }
                                        .padding(.horizontal, 20)
                                    }
                                } else if doctorService.acceptedPatients.isEmpty {
                                    VStack(spacing: 12) {
                                        Image(systemName: "calendar.badge.clock")
                                            .font(.system(size: 40))
                                            .foregroundColor(ColorTheme.textSecondary.opacity(0.5))
                                        
                                        Text("Nenhuma consulta agendada para hoje")
                                            .font(.subheadline)
                                            .foregroundColor(ColorTheme.textSecondary)
                                            .multilineTextAlignment(.center)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16)
                                            .fill(Color.gray.opacity(0.05))
                                    )
                                    .padding(.horizontal, 20)
                                } else {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 16) {
                                            ForEach(doctorService.acceptedPatients.prefix(3)) { appointment in
                                                ModernAppointmentCard(appointment: appointment)
                                            }
                                        }
                                        .padding(.horizontal, 20)
                                    }
                                }
                            }
                            
                            Spacer(minLength: 20)
                        }
                        .padding(.bottom, 20)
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
                    .environmentObject(callService)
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
            .sheet(isPresented: $showAvailabilityManagement) {
                DoctorAvailabilityManagementView(doctorId: currentUser.id)
            }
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
    struct ModernStatCard: View {
        let title: String
        let value: String
        let icon: String
        let color: Color
        
        var body: some View {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(color)
                    Spacer()
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(ColorTheme.textPrimary)
                    
                    Text(title)
                        .font(.caption)
                        .foregroundColor(ColorTheme.textSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(ColorTheme.cardBackground)
                    .shadow(color: color.opacity(0.1), radius: 8, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(color.opacity(0.1), lineWidth: 1)
            )
        }
    }
    
    struct ModernAppointmentCard: View {
        let appointment: ConsultationRequest
        @State private var patientImage: UIImage?
        private let storage = Storage.storage()
        
        var body: some View {
            VStack(spacing: 16) {
                // Patient Avatar
                Group {
                    if let patientImage = patientImage {
                        Image(uiImage: patientImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.circle.fill")
                            .resizable()
                            .foregroundColor(ColorTheme.primary)
                    }
                }
                .frame(width: 60, height: 60)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(ColorTheme.primary.opacity(0.2), lineWidth: 2)
                )
                
                VStack(spacing: 8) {
                    Text(appointment.patientName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(ColorTheme.textPrimary)
                        .lineLimit(1)
                    
                    if let time = appointment.time {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.caption)
                                .foregroundColor(ColorTheme.primary)
                            Text(time)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(ColorTheme.primary)
                        }
                    }
                    
                    Text("Consulta Agendada")
                        .font(.caption)
                        .foregroundColor(ColorTheme.textSecondary)
                }
            }
            .frame(width: 160)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(ColorTheme.cardBackground)
                    .shadow(color: .gray.opacity(0.1), radius: 10, x: 0, y: 4)
            )
            .onAppear { loadPatientImage() }
        }
        
        private func loadPatientImage() {
            Task { await fetchPatientImage() }
        }
        
        private func fetchPatientImage() async {
            // Same implementation as RealAppointmentCard
            let imageRef = storage.reference().child("profile_images/\(appointment.patientId).jpg")
            do {
                let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                    return
                }
            } catch {}
            
            let db = Firestore.firestore()
            var urlString: String?
            do {
                let doc = try await db.collection("pacientes").document(appointment.patientId).getDocument()
                if let data = doc.data() { urlString = data["profileImageURL"] as? String }
                if urlString == nil {
                    let doc2 = try await db.collection("patients").document(appointment.patientId).getDocument()
                    if let data2 = doc2.data() { urlString = data2["profileImageURL"] as? String }
                }
            } catch {}
            
            if let urlString = urlString, let url = URL(string: urlString) {
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    if let image = UIImage(data: data) {
                        await MainActor.run { self.patientImage = image }
                        return
                    }
                } catch {}
            }
            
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
}
