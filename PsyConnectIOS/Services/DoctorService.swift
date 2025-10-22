import Foundation
import FirebaseFirestore
import FirebaseAuth

@MainActor
class DoctorService: ObservableObject {
    private let notificationService = NotificationService.shared
    @Published var pendingRequests: [Appointment] = []
    @Published var scheduledAppointments: [Appointment] = []
    @Published var completedAppointments: [Appointment] = []
    @Published var todayAppointments: [Appointment] = []
    @Published var upcomingAppointments: [Appointment] = []
    @Published var allAppointments: [Appointment] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var doctorProfile: Doctor?
    
    private var db = Firestore.firestore()
    private var appointmentsListener: ListenerRegistration?
    private var doctorProfileListener: ListenerRegistration?
    private var processingRequests: Set<String> = []
    
    // Statistics
    @Published var todayStats: DoctorDashboardStats = DoctorDashboardStats()
    @Published var monthlyStats: DoctorDashboardStats = DoctorDashboardStats()
    
    init() {
        setupListeners()
    }
    
    deinit {
        appointmentsListener?.remove()
        doctorProfileListener?.remove()
    }
    
    // MARK: - Public Methods
    
    func loadDoctorProfile() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            let document = try await db.collection("doutores").document(doctorId).getDocument()
            if let doctor = Doctor(from: document) {
                self.doctorProfile = doctor
            }
        } catch {
            self.errorMessage = "Erro ao carregar perfil: \(error.localizedDescription)"
        }
    }
    
    func deleteAllCancelledRequestsForTesting() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .whereField("status", isEqualTo: AppointmentStatus.cancelled.rawValue)
                .getDocuments()
            
            for document in snapshot.documents {
                try await document.reference.delete()
                print("🗑️ Consulta cancelada deletada: \(document.documentID)")
            }
            
            print("🗑️ Limpeza total concluída: \(snapshot.documents.count) consultas canceladas removidas")
        } catch {
            print("🗑️ Erro na limpeza total: \(error.localizedDescription)")
        }
    }
    
    func cleanupCancelledRequests() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            // Busca consultas canceladas antigas (mais de 1 dia)
            let oneDayAgo = Date().addingTimeInterval(-24 * 60 * 60)
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .whereField("status", isEqualTo: "Cancelada")
                .whereField("updatedAt", isLessThan: Timestamp(date: oneDayAgo))
                .getDocuments()
            
            // Deleta consultas canceladas antigas
            for document in snapshot.documents {
                try await document.reference.delete()
                print("🗑️ Consulta cancelada deletada: \(document.documentID)")
            }
            
            print("🗑️ Limpeza concluída: \(snapshot.documents.count) consultas removidas")
        } catch {
            print("🗑️ Erro na limpeza: \(error.localizedDescription)")
        }
    }
    
    func loadData() async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        isLoading = true
        
        do {
            // Load doctor profile first
            await loadDoctorProfile()
            
            // Load all appointments for the doctor
            let snapshot = try await db.collection("appointments")
                .whereField("doctorId", isEqualTo: doctorId)
                .order(by: "scheduledDate", descending: false)
                .getDocuments()
            
            print("📊 Documentos encontrados para o doutor \(doctorId): \(snapshot.documents.count)")
            
            let appointments = snapshot.documents.compactMap { document -> Appointment? in
                return Appointment(from: document)
            }
            
            // Update all appointments
            self.allAppointments = appointments
            
            // Filter and categorize appointments
            self.pendingRequests = appointments.filter { 
                $0.status == .pending || $0.status == .paid 
            }
            
            self.scheduledAppointments = appointments.filter { 
                $0.status == .scheduled && $0.isUpcoming 
            }
            
            self.completedAppointments = appointments.filter { 
                $0.status == .completed 
            }
            
            // Today's appointments
            let today = Calendar.current.startOfDay(for: Date())
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()
            
            self.todayAppointments = appointments.filter { appointment in
                let appointmentDate = Calendar.current.startOfDay(for: appointment.scheduledDate)
                return appointmentDate >= today && appointmentDate < tomorrow && 
                       (appointment.status == .scheduled || appointment.status == .inProgress)
            }
            
            // Upcoming appointments (next 7 days)
            let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: today) ?? Date()
            self.upcomingAppointments = appointments.filter { appointment in
                appointment.scheduledDate >= Date() && 
                appointment.scheduledDate <= nextWeek &&
                (appointment.status == .scheduled || appointment.status == .paid)
            }.sorted { $0.scheduledDate < $1.scheduledDate }
            
            // Calculate statistics
            await calculateStatistics()
            
            self.isLoading = false
            
            print("📊 Dados carregados:")
            print("   - Pendentes: \(self.pendingRequests.count)")
            print("   - Agendadas: \(self.scheduledAppointments.count)")
            print("   - Hoje: \(self.todayAppointments.count)")
            print("   - Próximas: \(self.upcomingAppointments.count)")
            print("   - Concluídas: \(self.completedAppointments.count)")
            
        } catch {
            self.errorMessage = error.localizedDescription
            self.isLoading = false
            print("❌ Erro ao carregar dados: \(error.localizedDescription)")
        }
    }
    
    func setupListeners() {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        print("🔄 Configurando listeners em tempo real para o doutor: \(doctorId)")
        
        // Remove existing listeners
        appointmentsListener?.remove()
        doctorProfileListener?.remove()
        
        // Setup appointments listener
        appointmentsListener = db.collection("appointments")
            .whereField("doctorId", isEqualTo: doctorId)
            .addSnapshotListener { [weak self] querySnapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("❌ Erro no listener de appointments: \(error.localizedDescription)")
                    Task { @MainActor in
                        self.errorMessage = "Erro ao sincronizar dados: \(error.localizedDescription)"
                    }
                    return
                }
                
                guard let documents = querySnapshot?.documents else {
                    print("📭 Nenhum documento encontrado no listener")
                    return
                }
                
                print("🔄 Listener detectou \(documents.count) documentos")
                
                let appointments = documents.compactMap { Appointment(from: $0) }
                
                Task { @MainActor in
                    self.processAppointmentsUpdate(appointments)
                }
            }
        
        // Setup doctor profile listener
        doctorProfileListener = db.collection("doutores").document(doctorId)
            .addSnapshotListener { [weak self] documentSnapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("❌ Erro no listener de perfil: \(error.localizedDescription)")
                    return
                }
                
                guard let document = documentSnapshot else { return }
                
                if let doctor = Doctor(from: document) {
                    Task { @MainActor in
                        self.doctorProfile = doctor
                    }
                }
            }
    }
    
    private func processAppointmentsUpdate(_ appointments: [Appointment]) {
        // Update all appointments
        self.allAppointments = appointments
        
        // Filter and categorize
        self.pendingRequests = appointments.filter { 
            $0.status == .pending || $0.status == .paid 
        }
        
        self.scheduledAppointments = appointments.filter { 
            $0.status == .scheduled && $0.isUpcoming 
        }
        
        self.completedAppointments = appointments.filter { 
            $0.status == .completed 
        }
        
        // Today's appointments
        let today = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()
        
        self.todayAppointments = appointments.filter { appointment in
            let appointmentDate = Calendar.current.startOfDay(for: appointment.scheduledDate)
            return appointmentDate >= today && appointmentDate < tomorrow && 
                   (appointment.status == .scheduled || appointment.status == .inProgress)
        }
        
        // Upcoming appointments
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: today) ?? Date()
        self.upcomingAppointments = appointments.filter { appointment in
            appointment.scheduledDate >= Date() && 
            appointment.scheduledDate <= nextWeek &&
            (appointment.status == .scheduled || appointment.status == .paid)
        }.sorted { $0.scheduledDate < $1.scheduledDate }
        
        // Update statistics
        Task {
            await self.calculateStatistics()
        }
        
        print("🔄 Dados atualizados via listener:")
        print("   - Pendentes: \(self.pendingRequests.count)")
        print("   - Agendadas: \(self.scheduledAppointments.count)")
        print("   - Hoje: \(self.todayAppointments.count)")
    }
    
    func calculateStatistics() async {
        let today = Calendar.current.startOfDay(for: Date())
        let startOfMonth = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? today
        let endOfMonth = Calendar.current.dateInterval(of: .month, for: Date())?.end ?? Date()
        
        // Today's stats
        let todayAppointmentsCount = todayAppointments.count
        let todayCompletedCount = allAppointments.filter { appointment in
            Calendar.current.isDate(appointment.scheduledDate, inSameDayAs: today) && 
            appointment.status == .completed
        }.count
        
        let todayRevenue = allAppointments.filter { appointment in
            Calendar.current.isDate(appointment.scheduledDate, inSameDayAs: today) && 
            appointment.status == .completed
        }.reduce(0) { $0 + ($1.amountPaid ?? 0) }
        
        // Monthly stats
        let monthlyAppointments = allAppointments.filter { appointment in
            appointment.scheduledDate >= startOfMonth && appointment.scheduledDate <= endOfMonth
        }
        
        let monthlyCompletedCount = monthlyAppointments.filter { $0.status == .completed }.count
        let monthlyRevenue = monthlyAppointments.filter { $0.status == .completed }
            .reduce(0) { $0 + ($1.amountPaid ?? 0) }
        
        let monthlyNewPatients = Set(monthlyAppointments.map { $0.patientId }).count
        
        self.todayStats = DoctorDashboardStats(
            totalAppointments: todayAppointmentsCount,
            completedAppointments: todayCompletedCount,
            pendingAppointments: pendingRequests.count,
            totalRevenue: todayRevenue,
            newPatients: 0, // Calculate if needed
            averageRating: doctorProfile?.rating ?? 0.0
        )
        
        self.monthlyStats = DoctorDashboardStats(
            totalAppointments: monthlyAppointments.count,
            completedAppointments: monthlyCompletedCount,
            pendingAppointments: pendingRequests.count,
            totalRevenue: monthlyRevenue,
            newPatients: monthlyNewPatients,
            averageRating: doctorProfile?.rating ?? 0.0
        )
    }
    
    func handleRequest(requestId: String, accept: Bool) async {
        print("🔄 handleRequest chamado - requestId: \(requestId), accept: \(accept)")
        
        // Previne processamento múltiplo da mesma solicitação
        if processingRequests.contains(requestId) {
            print("🛑 Solicitação \(requestId) já está sendo processada. Ignorando...")
            return
        }
        
        processingRequests.insert(requestId)
        isLoading = true
        
        do {
            // Get current appointment data
            let appointmentDoc = try await db.collection("appointments").document(requestId).getDocument()
            guard var appointment = Appointment(from: appointmentDoc) else {
                throw NSError(domain: "DoctorService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Consulta não encontrada"])
            }
            
            // Update appointment status
            let newStatus: AppointmentStatus = accept ? .scheduled : .cancelled
            appointment.updateStatus(newStatus, by: Auth.auth().currentUser?.uid, reason: accept ? nil : "Recusada pelo médico")
            
            // Save to Firestore
            try await db.collection("appointments")
                .document(requestId)
                .setData(appointment.dictionary, merge: true)
            
            // Send notification to patient
            if accept {
                notificationService.sendAppointmentNotification(
                    patientId: appointment.patientId,
                    doctorName: appointment.doctorName,
                    appointmentId: requestId,
                    date: appointment.scheduledDate
                )
            } else {
                // Send cancellation notification
                notificationService.sendAppointmentCancellationNotification(
                    patientId: appointment.patientId,
                    doctorName: appointment.doctorName,
                    appointmentId: requestId
                )
            }
            
            print("✅ Consulta \(accept ? "aceita" : "recusada") com sucesso")
            
        } catch {
            self.errorMessage = error.localizedDescription
            print("❌ Erro ao processar consulta: \(error.localizedDescription)")
        }
        
        isLoading = false
        processingRequests.remove(requestId)
    }
    
    func startAppointment(_ appointmentId: String) async {
        do {
            let appointmentDoc = try await db.collection("appointments").document(appointmentId).getDocument()
            guard var appointment = Appointment(from: appointmentDoc) else {
                throw NSError(domain: "DoctorService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Consulta não encontrada"])
            }
            
            appointment.markAsStarted()
            
            try await db.collection("appointments")
                .document(appointmentId)
                .setData(appointment.dictionary, merge: true)
            
            print("▶️ Consulta iniciada: \(appointmentId)")
            
        } catch {
            self.errorMessage = "Erro ao iniciar consulta: \(error.localizedDescription)"
            print("❌ Erro ao iniciar consulta: \(error.localizedDescription)")
        }
    }
    
    func completeAppointment(_ appointmentId: String, notes: String? = nil) async {
        do {
            let appointmentDoc = try await db.collection("appointments").document(appointmentId).getDocument()
            guard var appointment = Appointment(from: appointmentDoc) else {
                throw NSError(domain: "DoctorService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Consulta não encontrada"])
            }
            
            appointment.markAsCompleted(notes: notes)
            
            try await db.collection("appointments")
                .document(appointmentId)
                .setData(appointment.dictionary, merge: true)
            
            print("✅ Consulta concluída: \(appointmentId)")
            
        } catch {
            self.errorMessage = "Erro ao concluir consulta: \(error.localizedDescription)"
            print("❌ Erro ao concluir consulta: \(error.localizedDescription)")
        }
    }
    
    func cancelAppointment(_ appointmentId: String, reason: String) async {
        do {
            let appointmentDoc = try await db.collection("appointments").document(appointmentId).getDocument()
            guard var appointment = Appointment(from: appointmentDoc) else {
                throw NSError(domain: "DoctorService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Consulta não encontrada"])
            }
            
            appointment.updateStatus(.cancelled, by: Auth.auth().currentUser?.uid, reason: reason)
            
            try await db.collection("appointments")
                .document(appointmentId)
                .setData(appointment.dictionary, merge: true)
            
            // Send cancellation notification
            notificationService.sendAppointmentCancellationNotification(
                patientId: appointment.patientId,
                doctorName: appointment.doctorName,
                appointmentId: appointmentId
            )
            
            print("❌ Consulta cancelada: \(appointmentId)")
            
        } catch {
            self.errorMessage = "Erro ao cancelar consulta: \(error.localizedDescription)"
            print("❌ Erro ao cancelar consulta: \(error.localizedDescription)")
        }
    }
    
    func updateOnlineStatus(_ isOnline: Bool) async {
        guard let doctorId = Auth.auth().currentUser?.uid else { return }
        
        do {
            try await db.collection("doutores")
                .document(doctorId)
                .updateData([
                    "isOnline": isOnline,
                    "updatedAt": Timestamp(date: Date())
                ])
            
            print("🔄 Status online atualizado: \(isOnline)")
            
        } catch {
            self.errorMessage = "Erro ao atualizar status: \(error.localizedDescription)"
            print("❌ Erro ao atualizar status online: \(error.localizedDescription)")
        }
    }
    
    func clearError() {
        errorMessage = nil
    }
    
    // MARK: - Patient Management
    
    func getPatientAppointments(_ patientId: String) -> [Appointment] {
        return allAppointments.filter { $0.patientId == patientId }
            .sorted { $0.scheduledDate > $1.scheduledDate }
    }
    
    func getPatientHistory(_ patientId: String) -> [Appointment] {
        return allAppointments.filter { 
            $0.patientId == patientId && $0.status == .completed 
        }.sorted { $0.scheduledDate > $1.scheduledDate }
    }
    
    // MARK: - Appointment Filtering
    
    func getAppointmentsByStatus(_ status: AppointmentStatus) -> [Appointment] {
        return allAppointments.filter { $0.status == status }
    }
    
    func getAppointmentsByDateRange(from startDate: Date, to endDate: Date) -> [Appointment] {
        return allAppointments.filter { 
            $0.scheduledDate >= startDate && $0.scheduledDate <= endDate 
        }.sorted { $0.scheduledDate < $1.scheduledDate }
    }
    
    func searchAppointments(query: String) -> [Appointment] {
        let lowercaseQuery = query.lowercased()
        return allAppointments.filter { appointment in
            appointment.patientName.lowercased().contains(lowercaseQuery) ||
            appointment.notes?.lowercased().contains(lowercaseQuery) == true
        }
    }
}

// MARK: - Doctor Dashboard Statistics

struct DoctorDashboardStats {
    var totalAppointments: Int = 0
    var completedAppointments: Int = 0
    var pendingAppointments: Int = 0
    var totalRevenue: Int = 0 // in cents
    var newPatients: Int = 0
    var averageRating: Double = 0.0
    
    var formattedRevenue: String {
        let euros = Double(totalRevenue) / 100.0
        return String(format: "€%.2f", euros)
    }
    
    var completionRate: Double {
        guard totalAppointments > 0 else { return 0.0 }
        return Double(completedAppointments) / Double(totalAppointments) * 100.0
    }
    
    var formattedCompletionRate: String {
        return String(format: "%.1f%%", completionRate)
    }
}