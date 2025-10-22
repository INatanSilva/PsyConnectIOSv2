import SwiftUI
import FirebaseFirestore
import FirebaseAuth
import FirebaseStorage

struct ConsultationRequest: Identifiable {
    let id: String
    let patientId: String
    let patientName: String
    let createdAt: Date
    let status: String
    let type: String
    let date: Date?
    let time: String?
}

struct DoctorPatientsView: View {
    @EnvironmentObject private var doctorService: DoctorService
    @EnvironmentObject private var callService: CallService
    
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
                        ForEach(doctorService.pendingRequests) { request in
                            RequestCard(request: request) { accepted in
                                Task {
                                    await doctorService.handleRequest(requestId: request.id, accept: accepted)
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
                        ForEach(doctorService.acceptedPatients) { patient in
                            AcceptedPatientCard(patient: patient)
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

struct RequestCard: View {
    let request: ConsultationRequest
    let onAction: (Bool) -> Void
    @State private var isProcessing = false
    @State private var patientImage: UIImage?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Profile Image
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
                .frame(width: 40, height: 40)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )

                VStack(alignment: .leading) {
                    Text(request.patientName)
                        .font(.headline)
                    if let date = request.date {
                        Text("Data: \(date.formatted(date: .long, time: .omitted))")
                            .font(.subheadline)
                    }
                    if let time = request.time {
                        Text("Horário: \(time)")
                            .font(.subheadline)
                    }
                    Text("Solicitado em: \(request.createdAt.formatted())")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                Spacer()
                
                if isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                        .frame(width: 20, height: 20)
                }
            }
            .onAppear { Task { await loadPatientImage() } }
            
            HStack(spacing: 12) {
                LoadingButton(
                    title: "Aceitar",
                    isLoading: isProcessing,
                    action: {
                        guard !isProcessing else { return }
                        isProcessing = true
                        print("🟢 Botão ACEITAR pressionado - passando true")
                        onAction(true)
                        // Reset processing state after a delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            isProcessing = false
                        }
                    }
                )
                
                LoadingButton(
                    title: "Recusar",
                    isLoading: isProcessing,
                    action: {
                        guard !isProcessing else { return }
                        isProcessing = true
                        print("🔴 Botão RECUSAR pressionado - passando false")
                        onAction(false)
                        // Reset processing state after a delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            isProcessing = false
                        }
                    }
                )
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
    }
}

extension RequestCard {
    private func loadPatientImage() async {
        let db = Firestore.firestore()
        do {
            var profileUrl: String?
            let doc = try await db.collection("pacientes").document(request.patientId).getDocument()
            if let data = doc.data() {
                profileUrl = data["profileImageURL"] as? String
            }
            if profileUrl == nil {
                let doc2 = try await db.collection("patients").document(request.patientId).getDocument()
                if let data2 = doc2.data() {
                    profileUrl = data2["profileImageURL"] as? String
                }
            }
            guard let urlString = profileUrl else { return }
            let storage = Storage.storage()
            let imageRef = storage.reference().child("profile_images/\(request.patientId).jpg")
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
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                }
            }
        } catch {
            // deixa placeholder
        }
    }
}

struct AcceptedPatientCard: View {
    let patient: ConsultationRequest
    @EnvironmentObject private var callService: CallService
    @State private var isInitiatingCall = false
    @State private var showCallView = false
    @State private var currentCallId: String?
    @State private var navigateToChat = false
    @State private var navigateToNotes = false
    @State private var patientImage: UIImage?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Profile Image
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
                .frame(width: 44, height: 44)
                .clipShape(Circle())
                .overlay(
                    Circle().stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(patient.patientName)
                        .font(.headline)
                    if let date = patient.date {
                        Text("Data: \(date.formatted(date: .long, time: .omitted))")
                            .font(.subheadline)
                    }
                    if let time = patient.time {
                        Text("Horário: \(time)")
                            .font(.subheadline)
                    }
                    Text("Aceito em: \(patient.createdAt.formatted())")
                        .font(.caption)
                        .foregroundColor(.gray)
                    
                    HStack {
                        Label("Status: \(patient.status)", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                }
                
                Spacer()
                
                // Call Button
                Button(action: {
                    initiateCall()
                }) {
                    HStack(spacing: 4) {
                        if isInitiatingCall {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .frame(width: 16, height: 16)
                        } else {
                            Image(systemName: "video.fill")
                                .font(.system(size: 16))
                        }
                        Text("Ligar")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(isInitiatingCall ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(isInitiatingCall)
            }
            .onAppear { Task { await loadPatientImage() } }
            
            // Actions: Chat and Notes
            HStack(spacing: 12) {
                Button(action: { navigateToChat = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 14))
                        Text("Chat")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(8)
                }
                .buttonStyle(BorderlessButtonStyle())

                Button(action: { navigateToNotes = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "note.text")
                            .font(.system(size: 14))
                        Text("Anotações")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.1))
                    .foregroundColor(.green)
                    .cornerRadius(8)
                }
                .buttonStyle(BorderlessButtonStyle())
            }
            .contentShape(Rectangle())
            // Hidden navigations controlled by state to avoid row-wide NavigationLink
            .background(
                Group {
                    NavigationLink(
                        destination: ChatView(
                            doctorId: Auth.auth().currentUser?.uid ?? "",
                            patientId: patient.patientId,
                            appointmentId: patient.id,
                            doctorName: nil,
                            patientName: patient.patientName,
                            otherDisplayName: patient.patientName
                        )
                        .environmentObject(callService),
                        isActive: $navigateToChat
                    ) { EmptyView() }
                    NavigationLink(
                        destination: PatientNoteView(
                            doctorId: Auth.auth().currentUser?.uid ?? "",
                            patientId: patient.patientId,
                            patientName: patient.patientName
                        ),
                        isActive: $navigateToNotes
                    ) { EmptyView() }
                }
            )
        }
        .padding(.vertical, 4)
        .fullScreenCover(isPresented: $showCallView) {
            if let callId = currentCallId {
                CallView(
                    callId: callId,
                    isInitiator: true,
                    patientName: patient.patientName
                )
            }
        }
    }
    
    private func initiateCall() {
        isInitiatingCall = true
        
        Task {
            do {
                let callId = try await callService.initiateCall(
                    to: patient.patientId,
                    patientName: patient.patientName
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

extension AcceptedPatientCard {
    private func loadPatientImage() async {
        let db = Firestore.firestore()
        do {
            // Primeiro tenta em 'pacientes'
            let doc = try await db.collection("pacientes").document(patient.patientId).getDocument()
            var profileUrl: String?
            if let data = doc.data() {
                profileUrl = data["profileImageURL"] as? String
            }
            if profileUrl == nil {
                // fallback se existir outra coleção
                let doc2 = try await db.collection("patients").document(patient.patientId).getDocument()
                if let data2 = doc2.data() {
                    profileUrl = data2["profileImageURL"] as? String
                }
            }
            guard let urlString = profileUrl else { return }
            let storage = Storage.storage()
            let imageRef = storage.reference().child("profile_images/\(patient.patientId).jpg")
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
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run { self.patientImage = image }
                }
            }
        } catch {
            // silenciosamente falha e mantém placeholder
        }
    }
}

struct LoadingButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.8)
                } else {
                    Text(title)
                        .fontWeight(.medium)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [
                        title == "Aceitar" ? Color.green : Color.red,
                        (title == "Aceitar" ? Color.green : Color.red).opacity(0.8)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .foregroundColor(.white)
            .cornerRadius(8)
        }
        .disabled(isLoading)
    }
}

#Preview {
    DoctorPatientsView()
        .environmentObject(DoctorService())
        .environmentObject(CallService())
}
