import SwiftUI
import FirebaseFirestore
import FirebaseAuth
import FirebaseStorage

// Using the new Appointment model instead of ConsultationRequest

struct DoctorPatientsView: View {
    @EnvironmentObject private var doctorService: DoctorService
    
    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Solicitações Pendentes")) {
                    if doctorService.isLoading {
                        ForEach(0..<3, id: \.self) { _ in
                            LoadingCard()
                                .frame(height: 120)
                                .listRowInsets(EdgeInsets())
                        }
                    } else if doctorService.pendingRequests.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "person.badge.clock")
                                .font(.system(size: 40))
                                .foregroundColor(.gray.opacity(0.5))
                            Text("Nenhuma solicitação pendente")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    } else {
                        ForEach(doctorService.pendingRequests) { appointment in
                            ModernRequestCard(appointment: appointment) { accepted in
                                Task {
                                    await doctorService.handleRequest(requestId: appointment.id, accept: accepted)
                                }
                            }
                        }
                    }
                }
                
                Section(header: Text("Pacientes Aceitos")) {
                    if doctorService.isLoading {
                        ForEach(0..<2, id: \.self) { _ in
                            LoadingCard()
                                .frame(height: 100)
                                .listRowInsets(EdgeInsets())
                        }
                    } else if doctorService.acceptedPatients.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 40))
                                .foregroundColor(.gray.opacity(0.5))
                            Text("Nenhum paciente aceito")
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    } else {
                        ForEach(doctorService.scheduledAppointments) { appointment in
                            ModernAcceptedPatientCard(appointment: appointment)
                        }
                    }
                }
            }
            .navigationTitle("Pacientes")
            .refreshable {
                await doctorService.loadData()
            }
            .alert("Erro", isPresented: .constant(doctorService.errorMessage != nil)) {
                Button("OK") {
                    doctorService.clearError()
                }
            } message: {
                if let errorMessage = doctorService.errorMessage {
                    Text(errorMessage)
                }
            }
            .onAppear {
                Task {
                    await doctorService.loadData()
                }
            }
        }
    }
}

struct ModernRequestCard: View {
    let appointment: Appointment
    let onAction: (Bool) -> Void
    @State private var isProcessing = false
    @State private var patientImage: UIImage?
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Modern Profile Avatar
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [ColorTheme.primary.opacity(0.1), ColorTheme.accent.opacity(0.1)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 60, height: 60)
                    
                    if let patientImage = patientImage {
                        Image(uiImage: patientImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 54, height: 54)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.circle.fill")
                            .font(.system(size: 30))
                            .foregroundColor(ColorTheme.primary)
                    }
                }
                .overlay(
                    Circle()
                        .stroke(ColorTheme.primary.opacity(0.2), lineWidth: 2)
                )
                .shadow(color: ColorTheme.primary.opacity(0.2), radius: 8, x: 0, y: 4)
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(appointment.patientName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(ColorTheme.textPrimary)
                    
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption)
                            .foregroundColor(ColorTheme.primary)
                        Text(appointment.formattedDate)
                            .font(.subheadline)
                            .foregroundColor(ColorTheme.textSecondary)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption)
                            .foregroundColor(ColorTheme.primary)
                        Text(appointment.scheduledTime)
                            .font(.subheadline)
                            .foregroundColor(ColorTheme.textSecondary)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: appointment.status.systemImageName)
                            .font(.caption)
                            .foregroundColor(.orange)
                        Text(appointment.status.displayName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.orange)
                    }
                }
                
                Spacer()
                
                if let amount = appointment.amountPaid {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Valor")
                            .font(.caption)
                            .foregroundColor(ColorTheme.textSecondary)
                        Text(appointment.formattedAmount)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(ColorTheme.primary)
                    }
                }
            }
            
            // Action buttons
            HStack(spacing: 12) {
                Button(action: {
                    guard !isProcessing else { return }
                    isProcessing = true
                    onAction(false)
                }) {
                    HStack(spacing: 8) {
                        if isProcessing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        Text("Recusar")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.red, Color.red.opacity(0.8)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(color: Color.red.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .disabled(isProcessing)
                
                Button(action: {
                    guard !isProcessing else { return }
                    isProcessing = true
                    onAction(true)
                }) {
                    HStack(spacing: 8) {
                        if isProcessing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        Text("Aceitar")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .disabled(isProcessing)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(ColorTheme.cardBackground)
                .shadow(color: .gray.opacity(0.1), radius: 15, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(ColorTheme.primary.opacity(0.1), lineWidth: 1)
        )
        .onAppear { 
            Task { 
                await loadPatientImage() 
            } 
        }
    }
}

extension ModernRequestCard {
    private func loadPatientImage() async {
        let db = Firestore.firestore()
        do {
            var profileUrl: String?
            let doc = try await db.collection("pacientes").document(appointment.patientId).getDocument()
            if let data = doc.data() {
                profileUrl = data["profileImageURL"] as? String
            }
            if profileUrl == nil {
                let doc2 = try await db.collection("patients").document(appointment.patientId).getDocument()
                if let data2 = doc2.data() {
                    profileUrl = data2["profileImageURL"] as? String
                }
            }
            guard let urlString = profileUrl else { 
                await generateDefaultAvatar()
                return 
            }
            let storage = Storage.storage()
            let imageRef = storage.reference().child("profile_images/\(appointment.patientId).jpg")
            do {
                let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                    return
                }
            } catch {
                // Ignora e tenta baixar diretamente
            }
            if let url = URL(string: urlString) {
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    if let image = UIImage(data: data) {
                        await MainActor.run { self.patientImage = image }
                    }
                } catch {
                    await generateDefaultAvatar()
                }
            } else {
                await generateDefaultAvatar()
            }
        } catch {
            await generateDefaultAvatar()
        }
    }
    
    private func generateDefaultAvatar() async {
        let patientName = appointment.patientName.replacingOccurrences(of: " ", with: "+")
        guard let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(patientName)&size=200&background=FF6B6B&color=fff&bold=true") else { return }
        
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

struct ModernAcceptedPatientCard: View {
    let appointment: Appointment
    @EnvironmentObject private var callService: CallService
    @EnvironmentObject private var doctorService: DoctorService
    @State private var isInitiatingCall = false
    @State private var showCallView = false
    @State private var currentCallId: String?
    @State private var navigateToChat = false
    @State private var navigateToNotes = false
    @State private var patientImage: UIImage?
    @State private var showActionSheet = false
    
    var body: some View {
        VStack(spacing: 16) {
            // Header with patient info
            HStack(spacing: 16) {
                // Modern Profile Avatar
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [ColorTheme.primary.opacity(0.1), ColorTheme.accent.opacity(0.1)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 60, height: 60)
                    
                    if let patientImage = patientImage {
                        Image(uiImage: patientImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 54, height: 54)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.circle.fill")
                            .font(.system(size: 30))
                            .foregroundColor(ColorTheme.primary)
                    }
                }
                .overlay(
                    Circle()
                        .stroke(ColorTheme.primary.opacity(0.2), lineWidth: 2)
                )
                .shadow(color: ColorTheme.primary.opacity(0.2), radius: 8, x: 0, y: 4)
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(appointment.patientName)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(ColorTheme.textPrimary)
                    
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption)
                            .foregroundColor(ColorTheme.primary)
                        Text(appointment.formattedDate)
                            .font(.subheadline)
                            .foregroundColor(ColorTheme.textSecondary)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption)
                            .foregroundColor(ColorTheme.primary)
                        Text(appointment.scheduledTime)
                            .font(.subheadline)
                            .foregroundColor(ColorTheme.textSecondary)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: appointment.status.systemImageName)
                            .font(.caption)
                            .foregroundColor(.green)
                        Text(appointment.status.displayName)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }
                }
                
                Spacer()
                
                // Quick action button
                Button(action: {
                    showActionSheet = true
                }) {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.title2)
                        .foregroundColor(ColorTheme.primary)
                }
            }
            
            // Action buttons row
            HStack(spacing: 12) {
                // Video call button
                Button(action: {
                    initiateCall()
                }) {
                    HStack(spacing: 8) {
                        if isInitiatingCall {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "video.fill")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        Text("Videochamada")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .disabled(isInitiatingCall)
                
                // Chat button
                Button(action: { navigateToChat = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Chat")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(ColorTheme.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(ColorTheme.primary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // Notes button
                Button(action: { navigateToNotes = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "note.text")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Notas")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.green)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.green.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(ColorTheme.cardBackground)
                .shadow(color: .gray.opacity(0.1), radius: 15, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(ColorTheme.primary.opacity(0.1), lineWidth: 1)
        )
        .onAppear { 
            Task { 
                await loadPatientImage() 
            } 
        }
        .background(
            Group {
                NavigationLink(
                    destination: ChatView(
                        doctorId: Auth.auth().currentUser?.uid ?? "",
                        patientId: appointment.patientId,
                        appointmentId: appointment.id,
                        doctorName: nil,
                        patientName: appointment.patientName,
                        otherDisplayName: appointment.patientName
                    ),
                    isActive: $navigateToChat
                ) { EmptyView() }
                NavigationLink(
                    destination: PatientNoteView(
                        doctorId: Auth.auth().currentUser?.uid ?? "",
                        patientId: appointment.patientId,
                        patientName: appointment.patientName
                    ),
                    isActive: $navigateToNotes
                ) { EmptyView() }
            }
        )
        .fullScreenCover(isPresented: $showCallView) {
            if let callId = currentCallId {
                CallView(
                    callId: callId,
                    isInitiator: true,
                    patientName: appointment.patientName
                )
            }
        }
        .actionSheet(isPresented: $showActionSheet) {
            ActionSheet(
                title: Text("Ações da Consulta"),
                message: Text("O que você gostaria de fazer?"),
                buttons: [
                    .default(Text("Iniciar Consulta")) {
                        Task {
                            await doctorService.startAppointment(appointment.id)
                        }
                    },
                    .default(Text("Concluir Consulta")) {
                        Task {
                            await doctorService.completeAppointment(appointment.id)
                        }
                    },
                    .destructive(Text("Cancelar Consulta")) {
                        Task {
                            await doctorService.cancelAppointment(appointment.id, reason: "Cancelada pelo médico")
                        }
                    },
                    .cancel()
                ]
            )
        }
    }
    
    private func initiateCall() {
        isInitiatingCall = true
        
        Task {
            do {
                let callId = try await callService.initiateCall(
                    to: appointment.patientId,
                    patientName: appointment.patientName
                )
                
                await MainActor.run {
                    currentCallId = callId
                    showCallView = true
                    isInitiatingCall = false
                }
            } catch {
                await MainActor.run {
                    isInitiatingCall = false
                    print("Error initiating call: \(error)")
                }
            }
        }
    }
}

extension ModernAcceptedPatientCard {
    private func loadPatientImage() async {
        let db = Firestore.firestore()
        do {
            // Primeiro tenta em 'pacientes'
            let doc = try await db.collection("pacientes").document(appointment.patientId).getDocument()
            var profileUrl: String?
            if let data = doc.data() {
                profileUrl = data["profileImageURL"] as? String
            }
            if profileUrl == nil {
                // fallback se existir outra coleção
                let doc2 = try await db.collection("patients").document(appointment.patientId).getDocument()
                if let data2 = doc2.data() {
                    profileUrl = data2["profileImageURL"] as? String
                }
            }
            guard let urlString = profileUrl else { return }
            let storage = Storage.storage()
            let imageRef = storage.reference().child("profile_images/\(appointment.patientId).jpg")
            do {
                let data = try await imageRef.data(maxSize: 5 * 1024 * 1024)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                    return
                }
            } catch {
                // Ignora e tenta baixar diretamente pela URL
            }
            if let url = URL(string: urlString) {
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    if let image = UIImage(data: data) {
                        await MainActor.run { self.patientImage = image }
                    }
                } catch {
                    // Generate default avatar
                    await generateDefaultAvatar()
                }
            } else {
                await generateDefaultAvatar()
            }
        } catch {
            await generateDefaultAvatar()
        }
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
    DoctorPatientsView()
        .environmentObject(DoctorService())
}
