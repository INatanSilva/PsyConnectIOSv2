import SwiftUI
import FirebaseStorage
import FirebaseFirestore
import FirebaseAuth
import UIKit


// MARK: - Image Cache Manager
class ImageCacheManager {
    static let shared = ImageCacheManager()
    private let cache = NSCache<NSString, UIImage>()
    
    private init() {
        cache.countLimit = 100 // Limite máximo de imagens em cache
    }
    
    func getImage(for key: String) -> UIImage? {
        return cache.object(forKey: key as NSString)
    }
    
    func setImage(_ image: UIImage, for key: String) {
        cache.setObject(image, forKey: key as NSString)
    }
}

// MARK: - Models
struct Doctor: Identifiable {
    let id: String
    let name: String
    let specialty: String
    let isOnline: Bool
    let profileImageURL: String?
    let priceEurCents: Int?
    let isPromoted: Bool
    let promotionExpiresAt: Date?
}

struct PatientAppointment: Identifiable {
    let id: String
    let doctorId: String
    let doctorName: String
    let doctorImageURL: String?
    let date: Date
    let time: String
    let status: PatientAppointmentStatus
}

enum PatientAppointmentStatus: String {
    case pending = "Aguardando Confirmação"
    case paid = "Pago"
    case scheduled = "Agendada"
    case completed = "Concluída"
    case cancelled = "Cancelada"
}

// MARK: - Main View
struct PatientDashboardView: View {
    @StateObject private var patientService = PatientService()
    @State private var selectedTab = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Home Tab
            NavigationView {
                ScrollView {
                    if isLoading {
                        VStack {
                            ProgressView()
                                .padding()
                            Text("Carregando doutores...")
                                .foregroundColor(.gray)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        VStack(spacing: 20) {
                            // Promoted Doctors Section
                            if !patientService.promotedDoctors.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Text("Doutores em Destaque")
                                            .font(.title2)
                                            .fontWeight(.bold)
                                        Spacer()
                                    }
                                    .padding(.horizontal)

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        LazyHStack(spacing: 15) {
                                            ForEach(patientService.promotedDoctors) { doctor in
                                                DoctorCard(doctor: doctor)
                                            }
                                        }
                                        .padding(.horizontal)
                                    }
                                    .frame(height: 300)
                                }
                            }
                            // Awaiting Confirmation Banner
                            if patientService.appointments.contains(where: { $0.status == .paid || $0.status == .pending }) {
                                HStack(alignment: .center, spacing: 12) {
                                    Image(systemName: "hourglass.circle.fill")
                                        .foregroundColor(.orange)
                                        .font(.system(size: 22))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Pagamento recebido, aguardando confirmação")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                        Text("O doutor precisa aceitar sua solicitação para concluir o agendamento.")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .background(Color.orange.opacity(0.1))
                                .cornerRadius(12)
                                .padding(.horizontal)
                            }
                            // Online Doctors Section
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Doutores Disponíveis")
                                        .font(.title)
                                        .fontWeight(.bold)
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        selectedTab = 3 // Switch to All Doctors tab
                                    }) {
                                        Image(systemName: "arrow.right.circle.fill")
                                            .font(.title2)
                                            .foregroundColor(.blue)
                                    }
                                }
                                .padding(.horizontal)
                                
                                if patientService.onlineDoctors.isEmpty {
                                    Text("Nenhum doutor online no momento")
                                        .foregroundColor(.gray)
                                        .padding()
                                } else {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        LazyHStack(spacing: 15) {
                                            ForEach(patientService.onlineDoctors) { doctor in
                                                DoctorCard(doctor: doctor)
                                            }
                                        }
                                        .padding(.horizontal)
                                    }
                                    .frame(height: 300) // Adjusted height for the smaller cards
                                }
                            }
                            
                            // Banner
                            PsyConnectBanner(onFindHelp: {
                                selectedTab = 3
                            })
                                .padding(.horizontal)

                            // Upcoming Appointments
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Próximas Consultas")
                                        .font(.title2)
                                        .fontWeight(.bold)
                                        .foregroundColor(.primary)
                                    
                                    Spacer()
                                    
                                    if !patientService.appointments.isEmpty {
                                        Text("\(patientService.appointments.count)")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.blue.opacity(0.1))
                                            .foregroundColor(.blue)
                                            .clipShape(Capsule())
                                    }
                                }
                                .padding(.horizontal)
                                
                                if patientService.appointments.isEmpty {
                                    VStack(spacing: 12) {
                                        Image(systemName: "calendar.badge.plus")
                                            .font(.system(size: 40))
                                            .foregroundColor(.gray.opacity(0.6))
                                        
                                        VStack(spacing: 4) {
                                            Text("Nenhuma consulta agendada")
                                                .font(.headline)
                                                .fontWeight(.medium)
                                                .foregroundColor(.primary)
                                            
                                            Text("Conecte-se com um doutor para agendar sua primeira consulta")
                                                .font(.subheadline)
                                                .foregroundColor(.secondary)
                                                .multilineTextAlignment(.center)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 32)
                                    .padding(.horizontal, 20)
                                    .background(
                                        RoundedRectangle(cornerRadius: 16)
                                            .fill(Color(.systemGray6))
                                    )
                                    .padding(.horizontal)
                                } else {
                                    LazyVStack(spacing: 12) {
                                        ForEach(Array(patientService.appointments.prefix(3))) { appointment in
                                            AppointmentCard(appointment: appointment, showActions: false) {
                                                Task {
                                                    await joinAppointment(appointment)
                                                }
                                            }
                                        }
                                    }
                                    .padding(.horizontal)
                                }
                            }
                        }
                        .padding(.vertical)
                    }
                }
                .navigationTitle("Dashboard")
                .refreshable {
                    await loadData()
                }
                .task {
                    await loadData()
                }
                .alert("Erro", isPresented: .constant(errorMessage != nil)) {
                    Button("OK") {
                        errorMessage = nil
                    }
                } message: {
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                    }
                }
            }
            .tabItem {
                Image(systemName: "house.fill")
                Text("Início")
            }
            .tag(0)
            
            // Appointments Tab
            NavigationView {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        // Solicitações Pendentes
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Solicitações Pendentes")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                let pendingCount = patientService.appointments.filter({ $0.status == .pending || $0.status == .paid }).count
                                if pendingCount > 0 {
                                    Text("\(pendingCount)")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.orange.opacity(0.1))
                                        .foregroundColor(.orange)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(.horizontal)
                            
                            if patientService.appointments.filter({ $0.status == .pending || $0.status == .paid }).isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "clock.badge")
                                        .font(.system(size: 30))
                                        .foregroundColor(.gray.opacity(0.6))
                                    Text("Nenhuma solicitação pendente")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(.systemGray6))
                                )
                                .padding(.horizontal)
                            } else {
                                LazyVStack(spacing: 12) {
                                    ForEach(patientService.appointments
                                        .filter { $0.status == .pending || $0.status == .paid }
                                        .sorted(by: { (a, b) in
                                            // Ordena: Pago primeiro, depois pendente
                                            if a.status == .paid && b.status != .paid { return true }
                                            if b.status == .paid && a.status != .paid { return false }
                                            return a.date < b.date
                                        })
                                    ) { appointment in
                                        AppointmentCard(appointment: appointment, showActions: true) {
                                            Task {
                                                await joinAppointment(appointment)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        
                        // Consultas Agendadas
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Consultas Agendadas")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                let scheduledCount = patientService.appointments.filter({ $0.status == .scheduled }).count
                                if scheduledCount > 0 {
                                    Text("\(scheduledCount)")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.blue.opacity(0.1))
                                        .foregroundColor(.blue)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(.horizontal)
                            
                            if patientService.appointments.filter({ $0.status == .scheduled }).isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "calendar.badge.checkmark")
                                        .font(.system(size: 30))
                                        .foregroundColor(.gray.opacity(0.6))
                                    Text("Nenhuma consulta agendada")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(.systemGray6))
                                )
                                .padding(.horizontal)
                            } else {
                                LazyVStack(spacing: 12) {
                                    ForEach(patientService.appointments.filter { $0.status == .scheduled }) { appointment in
                                        AppointmentCard(appointment: appointment, showActions: true) {
                                            Task {
                                                await joinAppointment(appointment)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                    .padding(.vertical)
                }
                .navigationTitle("Consultas")
                .refreshable {
                    await loadData()
                }
            }
            .tabItem {
                Image(systemName: "calendar")
                Text("Consultas")
            }
            .tag(1)
            
            // All Doctors Tab
            NavigationView {
                AllDoctorsView()
            }
            .tabItem {
                Image(systemName: "person.3.fill")
                Text("Doutores")
            }
            .tag(3)

            // Notes Tab (Patient)
            NavigationView {
                PatientNotesListView()
            }
            .tabItem {
                Image(systemName: "note.text")
                Text("Anotações")
            }
            .tag(4)
            
            // Profile Tab
            NavigationView {
                PatientProfileView()
            }
            .tabItem {
                Image(systemName: "person.fill")
                Text("Perfil")
            }
            .tag(2)
        }
        .environmentObject(patientService)
    }
    
    @MainActor
    private func loadData() async {
        isLoading = true
        do {
            try await patientService.fetchOnlineDoctors()
            try await patientService.fetchAppointments()
        } catch {
            errorMessage = "Erro ao carregar dados: \(error.localizedDescription)"
        }
        isLoading = false
    }
    
    private func joinAppointment(_ appointment: PatientAppointment) async {
        do {
            try await patientService.joinAppointment(appointmentId: appointment.id)
        } catch {
            errorMessage = "Erro ao entrar na consulta: \(error.localizedDescription)"
        }
    }
}

// MARK: - Supporting Views
struct DoctorCard: View {
    let doctor: Doctor
    @State private var profileImage: UIImage?
    @State private var isLoading = false
    @State private var showingConnectionAlert = false
    @State private var showingCalendarSelection = false
    @State private var selectedStartTime: Date?
    @State private var selectedEndTime: Date?
    @State private var errorMessage: String?
    @State private var showAwaitingConfirmation = false
    @EnvironmentObject private var patientService: PatientService
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Background Image
            if let profileImage = profileImage {
                Image(uiImage: profileImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 200, height: 280)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 200, height: 280)
            }
            
            // Gradient overlay
            LinearGradient(
                gradient: Gradient(colors: [.clear, .black.opacity(0.7)]),
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: 200, height: 280)
            
            // Doctor Info
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(doctor.name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text(doctor.specialty)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                    }
                    
                    Spacer()
                    
                    // Online Status
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                        .overlay(
                            Circle()
                                .stroke(Color.white, lineWidth: 1)
                        )
                }
                
                if let price = doctor.priceEurCents {
                    HStack {
                        Spacer()
                        Text(formatPrice(priceInCents: price))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.5))
                            .cornerRadius(10)
                    }
                }
                
                // Connect Button
                Button(action: {
                    showingCalendarSelection = true
                }) {
                    HStack {
                        Spacer()
                        Text("Agendar e Pagar")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(20)
                }
                .padding(.top, 4)
            }
            .padding(12)
        }
        .frame(width: 200, height: 280)
        .cornerRadius(15)
        .shadow(radius: 5)
        .overlay(alignment: .topLeading) {
            if doctor.isPromoted {
                Image(systemName: "star.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.yellow)
                    .padding(6)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Circle())
                    .padding(8)
            }
        }
        .sheet(isPresented: $showingCalendarSelection) {
            CalendarSelectionView(doctor: doctor) { startTime, endTime in
                Task {
                    isLoading = true
                    defer {
                        isLoading = false
                        showingCalendarSelection = false
                    }
                    let success = await PaymentManager.shared.processPayment(
                        for: doctor,
                        scheduledStartTime: startTime,
                        scheduledEndTime: endTime
                    )
                    await MainActor.run {
                        if success {
                            showAwaitingConfirmation = true
                        } else {
                            errorMessage = PaymentManager.shared.paymentError ?? "Falha no pagamento. Tente novamente."
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingCalendarSelection) {
            CalendarSelectionView(doctor: doctor) { startTime, endTime in
                Task {
                    let success = await PaymentManager.shared.processPayment(
                        for: doctor,
                        scheduledStartTime: startTime,
                        scheduledEndTime: endTime
                    )
                    await MainActor.run {
                        if success {
                            showAwaitingConfirmation = true
                        } else {
                            errorMessage = PaymentManager.shared.paymentError ?? "Falha no pagamento. Tente novamente."
                        }
                    }
                }
            }
        }
        .alert("Conectar com \(doctor.name)", isPresented: $showingConnectionAlert) {
            Button("Cancelar", role: .cancel) { }
            Button("Conectar") {
                Task {
                    isLoading = true
                    defer { isLoading = false }
                    
                    do {
                        await PaymentManager.shared.processPayment(
                            doctorId: doctor.id,
                            doctorName: doctor.name,
                            onSuccess: { paymentIntentId in
                                Task {
                                    do {
                                        // Criar consulta paga com o resultado do pagamento
                                        let db = Firestore.firestore()
                                        let currentUserId = Auth.auth().currentUser?.uid ?? ""
                                        let userDoc = try await db.collection("pacientes").document(currentUserId).getDocument()
                                        let patientName = (userDoc.data()?["name"] as? String) ?? "Paciente"
                                        
                                        try await patientService.createPaidAppointment(
                                            doctor: doctor, 
                                            patientName: patientName, 
                                            paymentIntentId: paymentIntentId, 
                                            amountEurCents: doctor.priceEurCents ?? 0
                                        )
                                        
                                        await MainActor.run { 
                                            showAwaitingConfirmation = true 
                                        }
                                    } catch {
                                        await MainActor.run {
                                            errorMessage = "Erro ao criar consulta: \(error.localizedDescription)"
                                        }
                                    }
                                }
                            },
                            onFailure: { error in
                                Task { @MainActor in
                                    errorMessage = "Erro no pagamento: \(error)"
                                }
                            }
                        )
                    } catch {
                        await MainActor.run {
                            errorMessage = "Erro ao processar pagamento: \(error.localizedDescription)"
                        }
                    }
                }
            }
        } message: {
            Text("Você fará o pagamento da consulta agora. Deseja continuar?")
        }
        .alert("Solicitação enviada", isPresented: $showAwaitingConfirmation) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Agendamento realizado. Aguarde a confirmação do doutor.")
        }
        .alert("Erro", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
        .onAppear {
            // Just get from cache, as images are pre-loaded
            if let urlString = doctor.profileImageURL,
               let cachedImage = ImageCacheManager.shared.getImage(for: urlString) {
                profileImage = cachedImage
            }
        }
    }

    private func formatPrice(priceInCents: Int) -> String {
        let euros = Double(priceInCents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.locale = Locale(identifier: "pt_PT")
        return formatter.string(from: NSNumber(value: euros)) ?? String(format: "€%.2f", euros)
    }
}

struct AppointmentCard: View {
    let appointment: PatientAppointment
    var showActions: Bool = true
    let onJoin: () -> Void
    @State private var doctorImage: UIImage?
    @State private var showChat = false
    @State private var showNote = false

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let doctorImage = doctorImage {
                    Image(uiImage: doctorImage)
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

            VStack(alignment: .leading, spacing: 4) {
                Text(appointment.doctorName)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(appointment.date, style: .date)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(appointment.time)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text(appointment.status.rawValue)
                        .font(.caption)
                        .fontWeight(.medium)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(statusColor(for: appointment.status).opacity(0.2))
                        .foregroundColor(statusColor(for: appointment.status))
                        .cornerRadius(8)
                    Spacer()
                }
            }

            Spacer()

            if appointment.status == .paid {
                Text("Aguardando confirmação do doutor")
                    .font(.caption)
                    .foregroundColor(.orange)
            } else if appointment.status == .scheduled {
                VStack(spacing: 8) {
                    Button(action: onJoin) {
                        HStack(spacing: 6) {
                            Image(systemName: "video.fill")
                                .font(.caption)
                            Text("Entrar")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(20)
                        .shadow(color: .blue.opacity(0.3), radius: 2, x: 0, y: 1)
                    }
                    .buttonStyle(BorderlessButtonStyle())

                    if showActions {
                        HStack(spacing: 8) {
                            Button(action: { showChat = true }) {
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .foregroundColor(.blue)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.blue.opacity(0.1))
                                    .cornerRadius(14)
                            }
                            .buttonStyle(BorderlessButtonStyle())

                            Button(action: { showNote = true }) {
                                Image(systemName: "note.text")
                                    .foregroundColor(.green)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(Color.green.opacity(0.1))
                                    .cornerRadius(14)
                            }
                            .buttonStyle(BorderlessButtonStyle())
                        }
                    }
                }
            }
        }
        .background(
            Group {
                NavigationLink(
                    destination: ChatView(
                        doctorId: appointment.doctorId,
                        patientId: Auth.auth().currentUser?.uid ?? "",
                        appointmentId: appointment.id,
                        doctorName: appointment.doctorName,
                        patientName: nil,
                        otherDisplayName: appointment.doctorName
                    ),
                    isActive: $showChat
                ) { EmptyView() }
                NavigationLink(
                    destination: SharedPatientNoteView(
                        doctorId: appointment.doctorId,
                        patientId: Auth.auth().currentUser?.uid ?? "",
                        doctorName: appointment.doctorName
                    ),
                    isActive: $showNote
                ) { EmptyView() }
            }
        )
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .gray.opacity(0.1), radius: 8, x: 0, y: 2)
        )
        .onAppear { loadDoctorImage() }
    }

    private func loadDoctorImage() {
        if let imageURL = appointment.doctorImageURL,
           let cachedImage = ImageCacheManager.shared.getImage(for: imageURL) {
            doctorImage = cachedImage
            return
        }
        Task { await loadDoctorImageFromFirebase() }
    }

    private func loadDoctorImageFromFirebase() async {
        guard let imageURL = appointment.doctorImageURL else { return }
        let storage = Storage.storage()
        let imageRef = storage.reference().child("profile_images/\(appointment.doctorId).jpg")
        do {
            let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
            if let image = UIImage(data: data) {
                ImageCacheManager.shared.setImage(image, for: imageURL)
                await MainActor.run { doctorImage = image }
            }
        } catch {
            await generateDefaultAvatar()
        }
    }

    private func generateDefaultAvatar() async {
        let doctorName = appointment.doctorName.replacingOccurrences(of: " ", with: "+")
        guard let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(doctorName)&size=200&background=007AFF&color=fff&bold=true") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
            if let defaultImage = UIImage(data: data) {
                if let imageURL = appointment.doctorImageURL {
                    ImageCacheManager.shared.setImage(defaultImage, for: imageURL)
                }
                await MainActor.run { doctorImage = defaultImage }
            }
        } catch {
            print("Erro ao gerar avatar padrão: \(error)")
        }
    }

    private func statusColor(for status: PatientAppointmentStatus) -> Color {
        switch status {
        case .pending: return .orange
        case .scheduled: return .blue
        case .completed: return .green
        case .cancelled: return .red
        case .paid: return .purple
        }
    }
}

struct PatientProfileView: View {
    @StateObject private var authService = FirebaseAuthService()
    @StateObject private var userService = UserService()
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showingEditProfile = false
    @State private var newName = ""
    @State private var showingPhotoPicker = false
    @State private var selectedImage: UIImage?
    private let storageService = StorageService()
    
    var body: some View {
        List {
            Section(header: Text("Informações Pessoais")) {
                VStack(spacing: 16) {
                    // Profile Image
                    if userService.isLoading {
                        ProgressView()
                            .frame(width: 100, height: 100)
                    } else {
                        ZStack(alignment: .bottomTrailing) {
                            Group {
                                if let selectedImage = selectedImage {
                                    Image(uiImage: selectedImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                } else if let profileURL = userService.currentUser?.profileImageURL,
                                          let url = URL(string: profileURL) {
                                    AsyncImage(url: url) { image in
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        Image(systemName: "person.circle.fill")
                                            .resizable()
                                            .foregroundColor(.blue)
                                    }
                                } else {
                                    Image(systemName: "person.circle.fill")
                                        .resizable()
                                        .foregroundColor(.blue)
                                }
                            }
                            .frame(width: 100, height: 100)
                            .clipShape(Circle())

                            Button(action: { showingPhotoPicker = true }) {
                                Image(systemName: "camera.fill")
                                    .foregroundColor(.white)
                                    .padding(6)
                                    .background(Color.blue)
                                    .clipShape(Circle())
                            }
                            .offset(x: 6, y: 6)
                        }
                    }
                    
                    // User Info
                    VStack(alignment: .center, spacing: 4) {
                        Text(userService.currentUser?.name ?? "Carregando...")
                            .font(.headline)
                        Text(userService.currentUser?.email ?? "")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Configurações")) {
                Button(action: {
                    showingEditProfile = true
                    newName = userService.currentUser?.name ?? ""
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
        .alert("Editar Nome", isPresented: $showingEditProfile) {
            TextField("Nome", text: $newName)
            Button("Cancelar", role: .cancel) { }
            Button("Salvar") {
                Task {
                    do {
                        try await userService.updateProfile(name: newName)
                    } catch {
                        errorMessage = error.localizedDescription
                        showError = true
                    }
                }
            }
        } message: {
            Text("Digite seu novo nome")
        }
        .sheet(isPresented: $showingPhotoPicker) {
            ImagePicker(image: $selectedImage) { image in
                Task { await handleImageSelected(image) }
            }
        }
        .onAppear {
            userService.loadCurrentUser()
        }
    }
}

// MARK: - All Doctors View
struct AllDoctorsView: View {
    @EnvironmentObject private var patientService: PatientService
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var selectedSpecialty = "Todas"
    
    let specialties = ["Todas", "Psicologia", "Psiquiatria", "Terapia", "Neuropsicologia", "Psicoterapia"]
    
    var filteredDoctors: [Doctor] {
        let doctors = patientService.allDoctors
        
        var filtered = doctors
        
        // Filter by search text
        if !searchText.isEmpty {
            filtered = filtered.filter { doctor in
                doctor.name.localizedCaseInsensitiveContains(searchText) ||
                doctor.specialty.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        // Filter by specialty
        if selectedSpecialty != "Todas" {
            filtered = filtered.filter { $0.specialty == selectedSpecialty }
        }
        
        return filtered
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search and Filter Bar
            VStack(spacing: 12) {
                // Search Bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    
                    TextField("Buscar doutores...", text: $searchText)
                        .textFieldStyle(PlainTextFieldStyle())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.systemGray6))
                .cornerRadius(10)
                
                // Specialty Filter
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(specialties, id: \.self) { specialty in
                            Button(action: {
                                selectedSpecialty = specialty
                            }) {
                                Text(specialty)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedSpecialty == specialty ? Color.blue : Color(.systemGray5))
                                    .foregroundColor(selectedSpecialty == specialty ? .white : .primary)
                                    .cornerRadius(15)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding()
            .background(Color(.systemBackground))
            
            // Doctors List
            if isLoading {
                VStack {
                    ProgressView()
                        .padding()
                    Text("Carregando doutores...")
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredDoctors.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.3")
                        .font(.system(size: 50))
                        .foregroundColor(.gray.opacity(0.6))
                    
                    Text("Nenhum doutor encontrado")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Tente ajustar sua busca ou filtros")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            } else {
                ScrollView {
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        ForEach(filteredDoctors) { doctor in
                            AllDoctorsCard(doctor: doctor)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Todos os Doutores")
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            await loadAllDoctors()
        }
        .task {
            await loadAllDoctors()
        }
        .alert("Erro", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
    }
    
    private func loadAllDoctors() async {
        isLoading = true
        do {
            try await patientService.fetchAllDoctors()
        } catch {
            errorMessage = "Erro ao carregar doutores: \(error.localizedDescription)"
        }
        isLoading = false
    }
}

// MARK: - Image Picker Representable
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    var onPicked: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.allowsEditing = true
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let edited = info[.editedImage] as? UIImage {
                parent.image = edited
                parent.onPicked(edited)
            } else if let original = info[.originalImage] as? UIImage {
                parent.image = original
                parent.onPicked(original)
            }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

extension PatientProfileView {
    private func handleImageSelected(_ image: UIImage) async {
        do {
            guard let userId = userService.currentUser?.id else { return }
            let urlString = try await storageService.uploadProfileImage(image, userId: userId)
            try await userService.updateProfileImage(urlString: urlString)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

// MARK: - All Doctors Card
struct AllDoctorsCard: View {
    let doctor: Doctor
    @State private var profileImage: UIImage?
    @State private var showingConnectionAlert = false
    @State private var showingCalendarSelection = false
    @State private var showAwaitingConfirmation = false
    @State private var errorMessage: String?
    @EnvironmentObject private var patientService: PatientService
    
    var body: some View {
        VStack(spacing: 12) {
            // Profile Image
            ZStack {
                if let profileImage = profileImage {
                    Image(uiImage: profileImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .foregroundColor(.blue)
                }
            }
            .frame(width: 80, height: 80)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            
            // Doctor Info
            VStack(spacing: 4) {
                Text(doctor.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                
                Text(doctor.specialty)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                if let price = doctor.priceEurCents {
                    Text(formatPrice(priceInCents: price))
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                }
                
                // Online Status
                HStack(spacing: 4) {
                    Circle()
                        .fill(doctor.isOnline ? Color.green : Color.gray)
                        .frame(width: 6, height: 6)
                    
                    Text(doctor.isOnline ? "Online" : "Offline")
                        .font(.caption2)
                        .foregroundColor(doctor.isOnline ? .green : .gray)
                }
            }
            
            // Connect Button
            Button(action: {
                showingCalendarSelection = true
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "person.badge.plus")
                        .font(.caption)
                    Text("Conectar")
                        .font(.caption)
                        .fontWeight(.medium)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(doctor.isOnline ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(15)
            }
            .disabled(!doctor.isOnline)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: .gray.opacity(0.1), radius: 4, x: 0, y: 2)
        )
        .overlay(alignment: .topLeading) {
            if doctor.isPromoted {
                Image(systemName: "star.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.yellow)
                    .padding(6)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Circle())
                    .padding(8)
            }
        }
        .sheet(isPresented: $showingCalendarSelection) {
            CalendarSelectionView(doctor: doctor) { startTime, endTime in
                Task {
                    let success = await PaymentManager.shared.processPayment(
                        for: doctor,
                        scheduledStartTime: startTime,
                        scheduledEndTime: endTime
                    )
                    await MainActor.run {
                        if success {
                            showAwaitingConfirmation = true
                        } else {
                            errorMessage = PaymentManager.shared.paymentError ?? "Falha no pagamento. Tente novamente."
                        }
                    }
                }
            }
        }
        .alert("Solicitação enviada", isPresented: $showAwaitingConfirmation) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Agendamento realizado. Aguarde a confirmação do doutor.")
        }
        .alert("Erro", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let errorMessage = errorMessage {
                Text(errorMessage)
            }
        }
        .onAppear {
            loadProfileImage()
        }
    }
    
    private func loadProfileImage() {
        if let urlString = doctor.profileImageURL,
           let cachedImage = ImageCacheManager.shared.getImage(for: urlString) {
            profileImage = cachedImage
        }
    }
    
    private func sendConnectionRequest() async {
        await PaymentManager.shared.processPayment(
            doctorId: doctor.id,
            doctorName: doctor.name,
            onSuccess: { paymentIntentId in
                Task {
                    do {
                        // Criar consulta paga com o resultado do pagamento
                        let db = Firestore.firestore()
                        let currentUserId = Auth.auth().currentUser?.uid ?? ""
                        let userDoc = try await db.collection("pacientes").document(currentUserId).getDocument()
                        let patientName = (userDoc.data()?["name"] as? String) ?? "Paciente"
                        
                        try await patientService.createPaidAppointment(
                            doctor: doctor, 
                            patientName: patientName, 
                            paymentIntentId: paymentIntentId, 
                            amountEurCents: doctor.priceEurCents ?? 0
                        )
                    } catch {
                        await MainActor.run {
                            errorMessage = "Erro ao criar consulta: \(error.localizedDescription)"
                        }
                    }
                }
            },
            onFailure: { error in
                Task { @MainActor in
                    errorMessage = "Erro no pagamento: \(error)"
                }
            }
        )
    }
    
    private func formatPrice(priceInCents: Int) -> String {
        let euros = Double(priceInCents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.locale = Locale(identifier: "pt_PT")
        return formatter.string(from: NSNumber(value: euros)) ?? String(format: "€%.2f", euros)
    }
}

#Preview {
    PatientDashboardView()
}

// (SVG banner removed by request; using asset image instead)
