import SwiftUI

struct PatientNoteView: View {
	@StateObject private var viewModel: PatientNoteViewModel
	let patientName: String

	init(doctorId: String, patientId: String, patientName: String) {
		_viewModel = StateObject(wrappedValue: PatientNoteViewModel(doctorId: doctorId, patientId: patientId))
		self.patientName = patientName
	}

	var body: some View {
		Form {
			if viewModel.isLoading {
				ProgressView()
			} else if let note = viewModel.note {
				Section(header: Text("Compartilhamento")) {
					Toggle("Compartilhar com paciente", isOn: binding(for: \.shareWithPatient))
				}
				Section(header: Text("Queixas e sintomas")) {
					TextEditor(text: binding(for: \.feelingsAndSymptoms))
						.frame(minHeight: 80)
				}
				Section(header: Text("Necessidades do paciente")) {
					TextEditor(text: binding(for: \.patientNeeds)).frame(minHeight: 80)
				}
				Section(header: Text("Encaminhamento")) {
					Toggle("Precisa de encaminhamento?", isOn: binding(for: \.referralNeeded))
					if note.referralNeeded {
						TextEditor(text: binding(for: \.referralDetails)).frame(minHeight: 60)
					}
				}
				Section(header: Text("Hipóteses diagnósticas")) {
					TextEditor(text: binding(for: \.diagnosticHypotheses)).frame(minHeight: 80)
				}
				Section(header: Text("Objetivos terapêuticos")) {
					TextEditor(text: binding(for: \.therapeuticGoals)).frame(minHeight: 80)
				}
				Section(header: Text("Intervenções realizadas")) {
					TextEditor(text: binding(for: \.interventions)).frame(minHeight: 80)
				}
				Section(header: Text("Observações")) {
					TextEditor(text: binding(for: \.observations)).frame(minHeight: 80)
				}
				Section(header: Text("Plano de cuidado")) {
					TextEditor(text: binding(for: \.carePlan)).frame(minHeight: 80)
				}
				Section(header: Text("Nível de risco")) {
					Picker("Risco", selection: binding(for: \.riskLevel)) {
						Text("Baixo").tag("Baixo")
						Text("Moderado").tag("Moderado")
						Text("Alto").tag("Alto")
					}
					.pickerStyle(SegmentedPickerStyle())
				}
			} else if let error = viewModel.errorMessage {
				Text(error).foregroundColor(.red)
			}
		}
		.navigationTitle("Anotações - \(patientName)")
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				Button("Salvar") { Task { await viewModel.save() } }
			}
		}
		.task { await viewModel.load() }
	}

	private func binding<Value>(for keyPath: WritableKeyPath<PatientNote, Value>) -> Binding<Value> {
		Binding<Value>(
			get: { viewModel.note?[keyPath: keyPath] ?? defaultValue(for: keyPath) },
			set: { newValue in viewModel.note?[keyPath: keyPath] = newValue }
		)
	}

	private func defaultValue<Value>(for keyPath: WritableKeyPath<PatientNote, Value>) -> Value {
		// Provide sensible defaults to avoid crashes if note is temporarily nil
		let defaultNote = PatientNote(
			id: "",
			doctorId: "",
			patientId: "",
			updatedAt: Date(),
			shareWithPatient: false,
			feelingsAndSymptoms: "",
			patientNeeds: "",
			referralNeeded: false,
			referralDetails: "",
			diagnosticHypotheses: "",
			therapeuticGoals: "",
			interventions: "",
			observations: "",
			carePlan: "",
			riskLevel: "Baixo"
		)
		return defaultNote[keyPath: keyPath]
	}
}

