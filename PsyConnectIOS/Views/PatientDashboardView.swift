import SwiftUI
import FirebaseStorage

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
}

struct Appointment: Identifiable {
    let id: String
    let doctorName: String
    let date: Date
    let time: String
    let status: AppointmentStatus
}

enum AppointmentStatus: String {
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
                    VStack(spacing: 20) {
                        // Online Doctors Section
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Doutores Online")
                                .font(.title2)
                                .fontWeight(.bold)
                                .padding(.horizontal)
                            
                            if patientService.onlineDoctors.isEmpty {
                                Text("Nenhum doutor online no momento")
                                    .foregroundColor(.gray)
                                    .padding()
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 15) {
                                        ForEach(patientService.onlineDoctors) { doctor in
                                            DoctorCard(doctor: doctor)
                                        }
                                    }
                                    .padding(.horizontal)
                                }
                            }
                        }
                        
                        // Upcoming Appointments
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Próximas Consultas")
                                .font(.title2)
                                .fontWeight(.bold)
                                .padding(.horizontal)
                            
                            if patientService.appointments.isEmpty {
                                Text("Nenhuma consulta agendada")
                                    .foregroundColor(.gray)
                                    .padding()
                            } else {
                                ForEach(patientService.appointments) { appointment in
                                    AppointmentCard(appointment: appointment) {
                                        Task {
                                            await joinAppointment(appointment)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical)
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
                List {
                    if patientService.appointments.isEmpty {
                        Text("Nenhuma consulta agendada")
                            .foregroundColor(.gray)
                    } else {
                        ForEach(patientService.appointments) { appointment in
                            AppointmentCard(appointment: appointment) {
                                Task {
                                    await joinAppointment(appointment)
                                }
                            }
                        }
                    }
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
    }
    
    private func loadData() async {
        isLoading = true
        do {
            async let doctorsTask = patientService.fetchOnlineDoctors()
            async let appointmentsTask = patientService.fetchAppointments()
            try await (doctorsTask, appointmentsTask)
        } catch {
            errorMessage = "Erro ao carregar dados: \(error.localizedDescription)"
        }
        isLoading = false
    }
    
    private func joinAppointment(_ appointment: Appointment) async {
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
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Doctor Image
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
            
            // Doctor Info
            VStack(alignment: .leading, spacing: 4) {
                Text(doctor.name)
                    .font(.headline)
                Text(doctor.specialty)
                    .font(.subheadline)
                    .foregroundColor(.gray)
                
                // Online Status
                HStack {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Online")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding()
        .frame(width: 160)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
        .onAppear {
            // Just get from cache, as images are pre-loaded
            if let urlString = doctor.profileImageURL,
               let cachedImage = ImageCacheManager.shared.getImage(for: urlString) {
                profileImage = cachedImage
            }
        }
    }
}

struct AppointmentCard: View {
    let appointment: Appointment
    let onJoin: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "person.circle.fill")
                    .resizable()
                    .frame(width: 40, height: 40)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading) {
                    Text(appointment.doctorName)
                        .font(.headline)
                    Text(appointment.date, style: .date)
                        .font(.subheadline)
                    Text(appointment.time)
                        .font(.subheadline)
                }
            }
            
            HStack {
                Text(appointment.status.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor(for: appointment.status))
                    .foregroundColor(.white)
                    .cornerRadius(8)
                
                Spacer()
                
                if appointment.status == .scheduled {
                    Button(action: onJoin) {
                        Text("Entrar")
                            .font(.caption)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
    
    private func statusColor(for status: AppointmentStatus) -> Color {
        switch status {
        case .scheduled:
            return .blue
        case .completed:
            return .green
        case .cancelled:
            return .red
        }
    }
}

struct PatientProfileView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var showError = false
    @State private var errorMessage = ""
    
    var body: some View {
        List {
            Section(header: Text("Informações Pessoais")) {
                HStack {
                    Image(systemName: "person.circle.fill")
                        .resizable()
                        .frame(width: 60, height: 60)
                        .foregroundColor(.blue)
                    
                    VStack(alignment: .leading) {
                        Text("Nome do Paciente")
                            .font(.headline)
                        Text("email@exemplo.com")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                .padding(.vertical, 8)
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
}

#Preview {
    PatientDashboardView()
} 