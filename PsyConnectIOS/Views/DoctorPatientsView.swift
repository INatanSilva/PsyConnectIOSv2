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
            }
            
            HStack {
                Button(action: { onAction(true) }) {
                    Text("Aceitar")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                
                Button(action: { onAction(false) }) {
                    Text("Recusar")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct AcceptedPatientCard: View {
    let patient: ConsultationRequest
    
    var body: some View {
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
        .padding(.vertical, 4)
    }
}

#Preview {
    DoctorPatientsView()
        .environmentObject(DoctorService())
} 