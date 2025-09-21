import SwiftUI
import FirebaseAuth

struct SharedPatientNoteView: View {
    @StateObject private var viewModel: PatientNoteViewModel
    let doctorName: String
    
    init(doctorId: String, patientId: String, doctorName: String) {
        _viewModel = StateObject(wrappedValue: PatientNoteViewModel(doctorId: doctorId, patientId: patientId, readOnlySharedForPatient: true))
        self.doctorName = doctorName
    }
    
    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
            } else if let note = viewModel.note {
                if note.shareWithPatient {
                    List {
                        Section(header: Text("Resumo do Doutor")) {
                            KeyValueRow(key: "Queixas e sintomas", value: note.feelingsAndSymptoms)
                            KeyValueRow(key: "Necessidades", value: note.patientNeeds)
                            if note.referralNeeded {
                                KeyValueRow(key: "Encaminhamento", value: note.referralDetails)
                            }
                            KeyValueRow(key: "Hipóteses diagnósticas", value: note.diagnosticHypotheses)
                            KeyValueRow(key: "Objetivos terapêuticos", value: note.therapeuticGoals)
                            KeyValueRow(key: "Intervenções", value: note.interventions)
                            KeyValueRow(key: "Plano de cuidado", value: note.carePlan)
                            KeyValueRow(key: "Nível de risco", value: note.riskLevel)
                        }
                    }
                } else {
                    ContentUnavailableView("Anotações não compartilhadas", systemImage: "eye.slash", description: Text("O doutor ainda não compartilhou anotações desta consulta."))
                }
            } else if let error = viewModel.errorMessage {
                Text(error).foregroundColor(.red)
            } else {
                ContentUnavailableView("Carregando anotações", systemImage: "note.text", description: Text("Aguarde enquanto buscamos o laudo do doutor."))
            }
        }
        .navigationTitle("Laudo de \(doctorName)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
    }
}

private struct KeyValueRow: View {
    let key: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(key).font(.footnote).foregroundColor(.secondary)
            Text(value.isEmpty ? "—" : value)
        }
        .padding(.vertical, 4)
    }
}

