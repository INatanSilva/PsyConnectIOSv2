import SwiftUI
import FirebaseFirestore
import FirebaseAuth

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
    
    var body: some View {
        NavigationView {
            List {
                if doctorService.isLoading {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView()
                                .padding()
                            Spacer()
                        }
                    }
                }
                
                Section(header: Text("Solicitações Pendentes")) {
                    if doctorService.pendingRequests.isEmpty {
                        Text("Nenhuma solicitação pendente")
                            .foregroundColor(.gray)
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
                    if doctorService.acceptedPatients.isEmpty {
                        Text("Nenhum paciente aceito")
                            .foregroundColor(.gray)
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
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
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
                        .scaleEffect(0.8)
                }
            }
            
            HStack(spacing: 12) {
                Button(action: { 
                    guard !isProcessing else { return }
                    isProcessing = true
                    print("🟢 Botão ACEITAR pressionado - passando true")
                    onAction(true) 
                }) {
                    HStack {
                        Spacer()
                        Text("Aceitar")
                            .fontWeight(.medium)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .background(isProcessing ? Color.gray : Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(isProcessing)
                
                Button(action: { 
                    guard !isProcessing else { return }
                    isProcessing = true
                    print("🔴 Botão RECUSAR pressionado - passando false")
                    onAction(false) 
                }) {
                    HStack {
                        Spacer()
                        Text("Recusar")
                            .fontWeight(.medium)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .background(isProcessing ? Color.gray : Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(isProcessing)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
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
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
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
                
                // Call button
                Button(action: {
                    initiateCall()
                }) {
                    HStack(spacing: 4) {
                        if isInitiatingCall {
                            ProgressView()
                                .scaleEffect(0.8)
                                .foregroundColor(.white)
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
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(isInitiatingCall)
            }
            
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
                        ),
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

#Preview {
    DoctorPatientsView()
        .environmentObject(DoctorService())
} 